# Authorization in Convex

The reference build of the `authorization` rule in `../standards/rules/authorization.md`. Read that rule first. This file shows the four pieces in code: the catalog, the viewer, the gateway, and the tests. Adapt names to the app, and keep the shape.

## Data

```typescript
// schema.ts (excerpt)
users: defineTable({
  authId: v.string(),
  email: v.string(),
  platformRole: v.optional(v.literal("superAdmin")),
}).index("by_authId", ["authId"]),

memberships: defineTable({
  userId: v.id("users"),
  workspaceId: v.id("workspaces"),
  role: v.union(v.literal("owner"), v.literal("admin"), v.literal("member")),
  status: v.union(v.literal("invited"), v.literal("active"), v.literal("suspended")),
})
  .index("by_userId_workspaceId", ["userId", "workspaceId"])
  .index("by_workspaceId_role", ["workspaceId", "role"]),

auditLog: defineTable({
  actorId: v.id("users"),
  action: v.string(),         // "role.change", "access.denied", "support.view"
  targetId: v.optional(v.string()),
  workspaceId: v.optional(v.id("workspaces")),
  detail: v.optional(v.string()),
}).index("by_workspaceId", ["workspaceId"]),
```

An app with one tenant drops `workspaceId` and keeps one membership per user. Records carry their owner and assignees as `ownerId` and `assigneeIds`, so the record rule can read them.

## The catalog: `convex/lib/permissions.ts`

```typescript
export const ROLES = ["member", "admin", "owner"] as const; // lowest rank first
export type Role = (typeof ROLES)[number];

/** Every permission and the roles that hold it. The PRD that settled it: prds/<roles PRD>.md. */
const CATALOG = {
  "tasks.read.all": ["member", "admin", "owner"],
  "tasks.edit.all": ["admin", "owner"],
  "tasks.edit.own": ["member"],
  "members.read": ["member", "admin", "owner"],
  "members.manage": ["admin", "owner"],
  "audit.read": ["owner"],
} as const satisfies Record<string, readonly Role[]>;

export type Permission = keyof typeof CATALOG;
type Strip<P> = P extends `${infer A}.all` ? A : P extends `${infer A}.own` ? A : P extends `${infer A}.assigned` ? A : P;
export type Action = Strip<Permission>;
export type Scope = "all" | "own" | "assigned";

export const rank = (role: Role) => ROLES.indexOf(role);

export function permissionsOf(role: Role): ReadonlySet<Permission> {
  return new Set((Object.keys(CATALOG) as Permission[]).filter((p) => (CATALOG[p] as readonly Role[]).includes(role)));
}

/** The widest scope of an action the holder has: "all" for an unscoped permission, null for none. */
export function scopeOf(held: ReadonlySet<Permission>, action: Action): Scope | null {
  if (held.has(action as Permission) || held.has(`${action}.all` as Permission)) return "all";
  if (held.has(`${action}.own` as Permission)) return "own";
  if (held.has(`${action}.assigned` as Permission)) return "assigned";
  return null;
}
```

Role names appear only in this file. A screen that hides a button calls `scopeOf` through a query that returns the viewer's permissions, never a role compare.

## The viewer: `convex/lib/viewer.ts`

```typescript
export interface Viewer {
  user: Doc<"users">;
  membership: Doc<"memberships"> | null; // null outside a workspace builder
  permissions: ReadonlySet<Permission>;
}

/**
 * A refusal throws, and a throw rolls back the mutation's writes, so refusals
 * go to the log stream as one structured line: ids and names, no personal data.
 */
export function refuse(message: "Not found" | "You don't have access to this", detail: { actor?: Id<"users">; action?: string; recordId?: string }) {
  console.warn(JSON.stringify({ event: "access.denied", message, ...detail }));
  return new ConvexError(message);
}
export const notFound = (detail: Parameters<typeof refuse>[1] = {}) => refuse("Not found", detail);

/** The signed-in app user, read through Better Auth's component so a revoked session fails. */
export async function requireUser(ctx: QueryCtx | MutationCtx): Promise<Doc<"users">> {
  const authUser = await authComponent.safeGetAuthUser(ctx);
  const user = authUser && (await ctx.db.query("users").withIndex("by_authId", (q) => q.eq("authId", authUser._id)).unique());
  if (!user) throw new ConvexError("Sign in to continue");
  return user;
}

/** The caller inside one workspace: user, then active membership, then the role's permissions. */
export async function requireViewer(ctx: QueryCtx | MutationCtx, workspaceId: Id<"workspaces">): Promise<Viewer> {
  const user = await requireUser(ctx);
  const membership = await ctx.db
    .query("memberships")
    .withIndex("by_userId_workspaceId", (q) => q.eq("userId", user._id).eq("workspaceId", workspaceId))
    .unique();
  if (membership?.status !== "active") throw notFound({ actor: user._id, recordId: workspaceId }); // a stranger can't tell the workspace exists
  return { user, membership, permissions: permissionsOf(membership.role) };
}

/** The record rule. Returns the record when the viewer's scope reaches it, else throws not found. */
export function authorize<R extends { ownerId?: Id<"users">; assigneeIds?: Id<"users">[] }>(
  viewer: Viewer, record: R | null, action: Action,
): R {
  const scope = scopeOf(viewer.permissions, action);
  const me = viewer.user._id;
  const reaches =
    scope === "all" ||
    (scope === "own" && record?.ownerId === me) ||
    (scope === "assigned" && (record?.ownerId === me || !!record?.assigneeIds?.includes(me)));
  if (!record || !reaches) throw notFound({ actor: me, action, recordId: (record as { _id?: string } | null)?._id });
  return record;
}
```

A record from another workspace also fails: load it, compare its `workspaceId` with `ctx.workspace._id`, and throw `notFound()` on a mismatch before `authorize`.

## The gateway: `convex/lib/functions.ts`

The only file that imports builders from `_generated/server`. `convex-helpers` passes extra fields of a function's definition, such as `allow`, to the builder's `input` as its third argument.

```typescript
import { customMutation, customQuery } from "convex-helpers/server/customFunctions";
import { mutation as rawMutation, query as rawQuery } from "../_generated/server";

const inWorkspace = {
  args: { workspaceId: v.id("workspaces") },
  input: async (ctx: QueryCtx, { workspaceId }: { workspaceId: Id<"workspaces"> }, { allow }: { allow: Action }) => {
    const viewer = await requireViewer(ctx, workspaceId);
    // A member knows the workspace exists, so a missing permission says so.
    if (!scopeOf(viewer.permissions, allow)) throw refuse("You don't have access to this", { actor: viewer.user._id, action: allow });
    const workspace = (await ctx.db.get(workspaceId))!;
    return {
      ctx: { viewer, workspace, authorize: <R extends Parameters<typeof authorize>[1]>(r: R, a: Action = allow) => authorize(viewer, r, a) },
      args: {},
    };
  },
};

/** Inside a workspace. The definition names its action: workspaceQuery({ allow: "tasks.read", args, handler }). */
export const workspaceQuery = customQuery(rawQuery, inWorkspace);
export const workspaceMutation = customMutation(rawMutation, inWorkspace);

/** Signed in, outside any workspace: the caller's own profile, the workspace switcher. */
export const userQuery = customQuery(rawQuery, { args: {}, input: async (ctx) => ({ ctx: { user: await requireUser(ctx) }, args: {} }) });
export const userMutation = customMutation(rawMutation, { args: {}, input: async (ctx) => ({ ctx: { user: await requireUser(ctx) }, args: {} }) });

/** No sign-in. Each use is listed with its reason in authorization.test.ts. */
export const publicQuery = rawQuery;

export { internalAction, internalMutation, internalQuery, httpAction } from "../_generated/server";
```

A function built on it:

```typescript
export const rename = workspaceMutation({
  allow: "tasks.edit",
  args: { taskId: v.id("tasks"), title: v.string() },
  handler: async (ctx, { taskId, title }) => {
    const task = await ctx.db.get(taskId);
    if (task?.workspaceId !== ctx.workspace._id) throw notFound();
    ctx.authorize(task); // .all passes, .own passes only for the owner
    await ctx.db.patch(taskId, { title });
  },
});
```

Platform staff get no workspace scope from `platformRole`. A support view is its own builder that checks `platformRole`, writes `support.view` to `auditLog` from a mutation that opens the session, and returns read-only data.

## Role changes: one function

```typescript
export function canAssignRole(actor: Viewer, target: Doc<"memberships">, next: Role, activeOwners: number): string | null {
  if (!scopeOf(actor.permissions, "members.manage")) return "You can't change roles";
  if (target.userId === actor.user._id) return "You can't change your own role";
  if (rank(target.role) > rank(actor.membership!.role) || rank(next) > rank(actor.membership!.role)) return "That role is above yours";
  if (target.role === "owner" && next !== "owner" && activeOwners <= 1) return "A workspace keeps at least one owner";
  return null;
}

export const changeRole = workspaceMutation({
  allow: "members.manage",
  args: { membershipId: v.id("memberships"), role: roleValidator },
  handler: async (ctx, { membershipId, role }) => {
    const target = await ctx.db.get(membershipId);
    if (target?.workspaceId !== ctx.workspace._id) throw notFound();
    const owners = await ctx.db.query("memberships")
      .withIndex("by_workspaceId_role", (q) => q.eq("workspaceId", ctx.workspace._id).eq("role", "owner"))
      .filter((q) => q.eq(q.field("status"), "active")).collect();
    const refusal = canAssignRole(ctx.viewer, target, role, owners.length);
    if (refusal) throw new ConvexError(refusal);
    await ctx.db.patch(membershipId, { role });
    await ctx.db.insert("auditLog", {
      actorId: ctx.viewer.user._id, action: "role.change", targetId: target.userId,
      workspaceId: ctx.workspace._id, detail: `${target.role} -> ${role}`,
    });
  },
});
```

Seed scripts and CLI grants run an internal mutation that calls `canAssignRole` with a system actor and writes the same audit row.

## Tokens

An API or MCP token row stores `userId`, `workspaceId`, and `scopes: Permission[]`. Its builder resolves the viewer as above, then intersects: `permissions = new Set([...viewer.permissions].filter((p) => token.scopes.includes(p)))`. A token can narrow a person's rights and never widen them.

## Tests: `convex/authorization.test.ts`

Two halves, both with `convex-test`:

1. **Coverage.** Load every module with `import.meta.glob`, list each exported function whose `isPublic` is true, and fail when one is missing from the call table below or from the public allowlist, each allowlist entry with its reason. Read each source file and fail when anything other than `lib/functions.ts` imports `query`, `mutation`, or `action` from `_generated/server`.
2. **Matrix.** A table with one entry per public function: its name, the action it needs, and a `run(caller, world)` that calls it. Seed one workspace with a user per role, a suspended member, and a stranger who belongs to another workspace. For each entry and each role, expect success exactly when `scopeOf(permissionsOf(role), action)` is not null, and `You don't have access to this` otherwise. The stranger and the suspended member expect `Not found`, and signed-out calls expect `Sign in to continue`. Record rules get their own cases: a member editing their own task passes, and another member's task fails as not found.

Since expectations come from the catalog, a pull request that changes who can do what shows it as a diff of `permissions.ts`, and the matrix proves the code follows.
