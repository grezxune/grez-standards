# Authorization in Convex

The reference build of the `authorization` rule in `../standards/rules/authorization.md`. Read that rule first. This file shows the pieces in code: the catalog, the viewer, the gateway, the access-change function, and the tests. It starts with the simplest setup, one built-in policy per member, which is where most apps begin. "Custom and personal policies" then shows what an app adds when owners need to tailor access. The gateway, the record rule, and the guard stay the same between the two. Adapt names to the app, and keep the shape.

## The catalog: `convex/lib/permissions.ts`

Both setups share it. It holds every permission, the built-in policies, and the pure functions the rest of the build and the tests call. It imports only `convex/values`, so `schema.ts` can import it.

```typescript
import { v, type Infer } from "convex/values";

/** Every permission, marked grantable or owner-only. An owner-only one appears in the Owner policy and in no other. */
export const PERMISSIONS = {
  "tasks.read.all": "grantable",
  "tasks.edit.all": "grantable",
  "tasks.edit.own": "grantable",
  "members.read": "grantable",
  "members.manage": "grantable",
  "policies.manage": "owner",
  "owners.manage": "owner",
  "audit.read": "owner",
} as const satisfies Record<string, "grantable" | "owner">;

export type Permission = keyof typeof PERMISSIONS;
export const isPermission = (p: string): p is Permission => Object.hasOwn(PERMISSIONS, p);
export const isGrantable = (p: string): p is Permission => isPermission(p) && PERMISSIONS[p] === "grantable";

/** The built-in policies, which are the app's roles. The PRD that settled them: prds/<access PRD>.md. */
export const builtInValidator = v.union(v.literal("owner"), v.literal("admin"), v.literal("member"));
export type BuiltIn = Infer<typeof builtInValidator>;
export const OWNER: BuiltIn = "owner";

export const BUILT_IN = {
  owner: Object.keys(PERMISSIONS) as Permission[],
  admin: ["tasks.read.all", "tasks.edit.all", "members.read", "members.manage"],
  member: ["tasks.read.all", "tasks.edit.own", "members.read"],
} as const satisfies Record<BuiltIn, readonly Permission[]>;

export type Scope = "own" | "assigned" | "all";
const WIDTH: Record<Scope, number> = { own: 0, assigned: 1, all: 2 };
type Strip<P> = P extends `${infer A}.all` ? A : P extends `${infer A}.own` ? A : P extends `${infer A}.assigned` ? A : P;
export type Action = Strip<Permission>;

/** A permission's action and scope. An unscoped permission, such as members.manage, counts as "all". */
export function split(p: Permission): { action: Action; scope: Scope } {
  const m = /^(.+)\.(own|assigned|all)$/.exec(p);
  return m ? { action: m[1] as Action, scope: m[2] as Scope } : { action: p as Action, scope: "all" };
}

/** The widest scope of an action the holder has, or null for none. */
export function scopeOf(held: Iterable<Permission>, action: Action): Scope | null {
  let widest: Scope | null = null;
  for (const p of held) {
    const { action: a, scope } = split(p);
    if (a === action && (widest === null || WIDTH[scope] > WIDTH[widest])) widest = scope;
  }
  return widest;
}

/** True when `held` gives p's action at p's scope or wider, so tasks.edit.all covers tasks.edit.own. */
export function covers(held: Iterable<Permission>, p: Permission): boolean {
  const { action, scope } = split(p);
  const have = scopeOf(held, action);
  return have !== null && WIDTH[have] >= WIDTH[scope];
}

/** A custom or personal policy's stored differences from its base. A custom policy with no base keeps its whole list in `added`. */
export interface Diff { added: string[]; removed: string[] }

/** What a custom or personal policy gives: its base's current permissions, plus additions, minus removals. Only grantable permissions count. */
export function withDiff(base: Iterable<Permission>, diff: Diff): Set<Permission> {
  const gives = new Set<Permission>([...base, ...diff.added].filter(isGrantable));
  for (const p of diff.removed) gives.delete(p as Permission);
  return gives;
}

/** One personal edit. Turning p on drops its removal, and adds it when the base lacks it. Turning it off does the reverse. */
export function toggle(base: ReadonlySet<Permission>, diff: Diff, p: Permission, on: boolean): Diff {
  const added = diff.added.filter((x) => x !== p);
  const removed = diff.removed.filter((x) => x !== p);
  if (on && !base.has(p)) added.push(p);
  if (!on && base.has(p)) removed.push(p);
  return { added, removed };
}

/** The differences that make a policy give `want`. It toggles only the permissions that change, so every other stored difference stays. */
export function reshape(base: ReadonlySet<Permission>, diff: Diff, want: ReadonlySet<Permission>): Diff {
  const has = withDiff(base, diff);
  let next = diff;
  for (const p of new Set([...has, ...want])) if (has.has(p) !== want.has(p)) next = toggle(base, next, p, want.has(p));
  return next;
}
```

Role names appear only in this file. Other files say `OWNER`, never `"owner"`. A screen that hides a button calls `scopeOf` through a query that returns the viewer's permissions, never a role compare. Since `toggle` only touches the one permission, turning a permission on and then off leaves no differences, and the person holds the base again.

## The simplest setup: one built-in policy per member

Each membership holds one grant, its role, which names a built-in policy. Nothing else is stored.

### Data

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
  role: builtInValidator,     // the member's one grant: a built-in policy from the catalog
  status: v.union(v.literal("invited"), v.literal("active"), v.literal("suspended")),
})
  .index("by_userId_workspaceId", ["userId", "workspaceId"])
  .index("by_workspaceId_role", ["workspaceId", "role"]),

pendingChanges: defineTable({
  workspaceId: v.id("workspaces"),
  requestedBy: v.id("users"),
  change: changeValidator,    // an owner change, as its requester sent it, waiting for a second owner
}).index("by_workspaceId", ["workspaceId"]),

auditLog: defineTable({
  actorId: v.id("users"),
  action: v.string(),         // "access.change", "access.pending", "support.view"
  targetId: v.optional(v.string()),
  workspaceId: v.optional(v.id("workspaces")),
  detail: v.optional(v.string()),
}).index("by_workspaceId", ["workspaceId"]),
```

An app with one tenant drops `workspaceId` and keeps one membership per user. Records carry their `workspaceId`, and their owner and assignees as `ownerId` and `assigneeIds`, so the record rule can read them.

### The viewer: `convex/lib/viewer.ts`

```typescript
/** One grant the viewer holds, resolved to what it gives now. */
export interface HeldGrant {
  id: string;                          // the grant's id, or the membership's for the grant its role holds
  builtIn: BuiltIn | null;             // the built-in policy it holds, if any
  policy: string;                      // the name a screen shows, which for a personal policy is its base's
  customized: boolean;                 // true for a personal policy
  permissions: ReadonlySet<Permission>;
  limits: ReadonlySet<string> | null;  // the record ids a limited grant reaches, or null for every record
  endsAt: number | null;
}

export interface Viewer {
  user: Doc<"users">;
  membership: Doc<"memberships"> | null; // null for the system actor
  grants: HeldGrant[];
  permissions: ReadonlySet<Permission>;  // every grant's together, for the gateway and for screens
}

/**
 * A refusal throws, and a throw rolls back the mutation's writes, so refusals
 * go to the log stream as one structured line: ids and names, no personal data.
 */
export function refuse(message: string, detail: { actor?: Id<"users">; action?: string; recordId?: string }) {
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

/** The caller inside one workspace. A stranger and a suspended member get not found, so neither can tell the workspace exists. */
export async function requireViewer(ctx: QueryCtx | MutationCtx, workspaceId: Id<"workspaces">): Promise<Viewer> {
  const user = await requireUser(ctx);
  const viewer = await viewerFor(ctx, user, workspaceId);
  if (!viewer) throw notFound({ actor: user._id, recordId: workspaceId });
  return viewer;
}

/** Any user's access in a workspace, or null when they aren't an active member. */
export async function viewerFor(ctx: QueryCtx | MutationCtx, user: Doc<"users">, workspaceId: Id<"workspaces">): Promise<Viewer | null> {
  const membership = await membershipOf(ctx, workspaceId, user._id);
  if (membership?.status !== "active") return null;
  const grants = await loadGrants(ctx, membership);
  return { user, membership, grants, permissions: new Set(grants.flatMap((g) => [...g.permissions])) };
}

export const membershipOf = (ctx: QueryCtx | MutationCtx, workspaceId: Id<"workspaces">, userId: Id<"users">) =>
  ctx.db.query("memberships").withIndex("by_userId_workspaceId", (q) => q.eq("userId", userId).eq("workspaceId", workspaceId)).unique();

/** The grants a membership holds. In this setup its role is its one grant, with no record limits and no end. */
export async function loadGrants(_ctx: QueryCtx | MutationCtx, membership: Doc<"memberships">): Promise<HeldGrant[]> {
  return [builtInGrant(membership._id, membership.role)];
}

export const builtInGrant = (id: string, policy: BuiltIn): HeldGrant =>
  ({ id, builtIn: policy, policy, customized: false, permissions: new Set(BUILT_IN[policy]), limits: null, endsAt: null });

/** What the record rule reads: the record's workspace, owner, assignees, and the ids a record limit can name. */
export type Reachable = { _id: string; workspaceId: Id<"workspaces">; ownerId?: Id<"users">; assigneeIds?: Id<"users">[]; projectId?: string };

/** The ids a record limit can name for this record: its own, and the project it sits in. Adapt to the app's containers. */
const limitIds = (r: Reachable) => (r.projectId ? [r._id, r.projectId] : [r._id]);

/** True when one of the viewer's grants reaches the record for this action. */
export function reaches(viewer: Viewer, record: Reachable, action: Action): boolean {
  const me = viewer.user._id;
  if (record.workspaceId !== viewer.membership?.workspaceId) return false; // another workspace's record
  return viewer.grants.some((g) => {
    const scope = scopeOf(g.permissions, action);
    const inScope =
      scope === "all" ||
      (scope === "own" && record.ownerId === me) ||
      (scope === "assigned" && (record.ownerId === me || !!record.assigneeIds?.includes(me)));
    return inScope && (g.limits === null || limitIds(record).some((id) => g.limits!.has(id)));
  });
}

/** The record rule. Returns the record when one of the viewer's grants reaches it, else throws not found. */
export function authorize<R extends Reachable>(viewer: Viewer, record: R | null, action: Action): R {
  if (!record || !reaches(viewer, record, action)) throw notFound({ actor: viewer.user._id, action, recordId: record?._id });
  return record;
}
```

`reaches` compares the record's `workspaceId` with the viewer's, so a record from another workspace answers not found without a check in each handler. An app with one tenant drops that line with the field. A list query keeps the rows `reaches` passes, so one hidden row never fails the whole list.

### The gateway: `convex/lib/functions.ts`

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
      ctx: { viewer, workspace, authorize: <R extends Reachable>(r: R | null, a: Action = allow) => authorize(viewer, r, a) },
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
    ctx.authorize(await ctx.db.get(taskId)); // .all passes, .own passes only for the owner, another workspace's task is not found
    await ctx.db.patch(taskId, { title });
  },
});
```

Platform staff get no workspace scope from `platformRole`. A support view is its own builder that checks `platformRole`, writes `support.view` to `auditLog` from a mutation that opens the session, and returns read-only data.

### Access changes: one function

Every change goes the same way. `planChange` works out what it would do, as each person's grants before and after. `refusal` runs the checks on that plan. `applyChange` holds an owner change for a second owner, or writes the change and its audit row in the same transaction.

```typescript
// convex/lib/changes.ts. It imports only convex/values and the catalog, so schema.ts can import it.
export const changeValidator = v.object({
  userId: v.id("users"),
  role: v.optional(builtInValidator),
  status: v.optional(v.union(v.literal("active"), v.literal("suspended"))),
});
export type Change = Infer<typeof changeValidator>;
```

```typescript
// convex/lib/access.ts
type Status = "invited" | "active" | "suspended";

/** One person's membership status and grants in the workspace, before and after a change. */
export interface Effect {
  userId: Id<"users">;
  status: { before: Status; after: Status };
  before: HeldGrant[];
  after: HeldGrant[];
}

/** What a change would do, worked out before anything is written. */
export interface Plan {
  effects: Effect[];
  stored: string[];         // permissions it writes into a custom or personal policy
  owners: Set<Id<"users">>; // the workspace's active owners before the change
  write: (ctx: MutationCtx) => Promise<void>;
}

const fingerprint = (g: HeldGrant) => JSON.stringify([g.id, [...g.permissions].sort(), g.limits && [...g.limits].sort(), g.endsAt]);

/** The grants a change touches: added, removed, or giving something else. A status change, such as a suspension, touches every grant. */
function touched(effect: Effect): HeldGrant[] {
  const both = [...effect.before, ...effect.after];
  if (effect.status.before !== effect.status.after) return both;
  const kept = new Set(effect.before.map(fingerprint).filter((f) => effect.after.some((g) => fingerprint(g) === f)));
  return both.filter((g) => !kept.has(fingerprint(g)));
}

/** True when one of the actor's grants gives p at least as widely as `grant`: the same scope or wider, every record it reaches, for as long as it lasts. */
function holds(actor: Viewer, p: Permission, grant: HeldGrant): boolean {
  return actor.grants.some((a) =>
    covers(a.permissions, p) &&
    (a.limits === null || (grant.limits !== null && [...grant.limits].every((id) => a.limits!.has(id)))) &&
    (a.endsAt === null || (grant.endsAt !== null && grant.endsAt <= a.endsAt)));
}

/** True when the grants include the Owner policy. The change function refuses record limits and an end on an Owner grant. */
const ownerGrant = (grants: HeldGrant[]) => grants.some((g) => g.builtIn === OWNER && g.limits === null && g.endsAt === null);

/** The active owners once the change is written. */
function ownersAfter(plan: Plan): Set<Id<"users">> {
  const owners = new Set(plan.owners);
  for (const e of plan.effects) {
    if (e.status.after === "active" && ownerGrant(e.after)) owners.add(e.userId);
    else owners.delete(e.userId);
  }
  return owners;
}

/** True when the change adds or removes an owner. An invited member who holds the Owner policy counts, so an owner invite waits too. */
const changesOwners = (plan: Plan) => plan.effects.some((e) =>
  (e.status.before !== "suspended" && ownerGrant(e.before)) !== (e.status.after !== "suspended" && ownerGrant(e.after)));

/** The guard. Returns why a change is refused, or null when it may go ahead. */
export function refusal(actor: Viewer, plan: Plan): string | null {
  if (plan.stored.some((p) => !isGrantable(p))) return "Only the Owner policy holds that permission";
  for (const effect of plan.effects) {
    if (effect.userId === actor.user._id) return "You can't change your own access";
    for (const grant of touched(effect)) {
      for (const p of grant.permissions) if (!holds(actor, p, grant)) return "That reaches past your own access";
    }
  }
  if (ownersAfter(plan).size === 0) return "A workspace keeps at least one owner";
  return null;
}

/** The one way access changes. Holds an owner change for a second owner, or writes it and its audit row in this transaction. */
export async function applyChange(
  ctx: MutationCtx, workspaceId: Id<"workspaces">, actor: Viewer, change: Change, plan: Plan, confirmedBy?: Id<"users">,
): Promise<"done" | "pending"> {
  const targets = plan.effects.map((e) => e.userId).join(",");
  const refused = refusal(actor, plan);
  if (refused) throw refuse(refused, { actor: actor.user._id, action: "access.change", recordId: targets });
  const row = {
    actorId: actor.user._id, workspaceId, targetId: targets,
    // What the change replaced, so a mistaken change can be put back.
    detail: JSON.stringify({ change, confirmedBy, before: plan.effects.map((e) => e.before.map(describe)) }),
  };
  if (changesOwners(plan) && plan.owners.size >= 2 && !confirmedBy) {
    await ctx.db.insert("pendingChanges", { workspaceId, requestedBy: actor.user._id, change });
    await ctx.db.insert("auditLog", { ...row, action: "access.pending" });
    return "pending";
  }
  await plan.write(ctx);
  await ctx.db.insert("auditLog", { ...row, action: "access.change" });
  return "done";
}

const describe = (g: HeldGrant) => ({ policy: g.policy, customized: g.customized, permissions: [...g.permissions], limits: g.limits && [...g.limits], endsAt: g.endsAt });
```

The guard compares permissions, never role ranks. A person who changes a grant must hold everything the grant gives, before and after, so an admin can change a member or another admin, and only an owner can change an owner. Owners come from each effect's status and Owner grant, so no plan works them out by hand.

```typescript
// convex/access/plan.ts
/** Works out what a change would do. A confirmation calls it again, against the grants as they are then. */
export async function planChange(ctx: MutationCtx, workspaceId: Id<"workspaces">, change: Change): Promise<Plan> {
  const target = await membershipOf(ctx, workspaceId, change.userId);
  if (!target) throw notFound({ recordId: change.userId });
  const next = { role: change.role ?? target.role, status: change.status ?? target.status };
  return {
    effects: [{
      userId: target.userId,
      status: { before: target.status, after: next.status },
      before: [builtInGrant(target._id, target.role)],
      after: [builtInGrant(target._id, next.role)],
    }],
    stored: [],
    owners: await activeOwners(ctx, workspaceId),
    write: async (ctx) => { await ctx.db.patch(target._id, next); },
  };
}

/** The workspace's active owners. A change that would leave none is refused. */
export async function activeOwners(ctx: QueryCtx, workspaceId: Id<"workspaces">): Promise<Set<Id<"users">>> {
  const rows = await ctx.db.query("memberships")
    .withIndex("by_workspaceId_role", (q) => q.eq("workspaceId", workspaceId).eq("role", OWNER))
    .collect();
  return new Set(rows.filter((m) => m.status === "active").map((m) => m.userId));
}
```

```typescript
// convex/access/mutations.ts
export const changeAccess = workspaceMutation({
  allow: "members.manage",
  args: { change: changeValidator },
  handler: async (ctx, { change }) =>
    applyChange(ctx, ctx.workspace._id, ctx.viewer, change, await planChange(ctx, ctx.workspace._id, change)),
});

/** A second owner confirms an owner change. The guard runs again, as the requester, against the grants as they are now. */
export const confirmChange = workspaceMutation({
  allow: "owners.manage",
  args: { pendingId: v.id("pendingChanges") },
  handler: async (ctx, { pendingId }) => {
    const pending = await ctx.db.get(pendingId);
    if (pending?.workspaceId !== ctx.workspace._id) throw notFound();
    if (pending.requestedBy === ctx.viewer.user._id) throw refuse("A second owner confirms this", { actor: ctx.viewer.user._id, action: "access.confirm" });
    await ctx.db.delete(pendingId);
    const requester = await ctx.db.get(pending.requestedBy);
    const actor = requester?.authId === SYSTEM ? await systemActor(ctx) : requester && (await viewerFor(ctx, requester, ctx.workspace._id));
    if (!actor) return "lapsed"; // the requester left the workspace
    const plan = await planChange(ctx, ctx.workspace._id, pending.change);
    return applyChange(ctx, ctx.workspace._id, actor, pending.change, plan, ctx.viewer.user._id);
  },
});
```

The owner being removed may be the one who confirms, so a workspace with two owners can still remove one. The requester, or any owner, can cancel a pending change, which deletes it.

An invite is an access change too. It plans as an invited member who held no grants, so an invite that gives the Owner policy waits for a second owner like any owner change. Accepting it only sets the status to active, since its grants were already checked.

Seed scripts, CLI grants, and scheduled jobs run an internal mutation that calls `applyChange` as the system actor. It still can't leave a workspace with no owner.

```typescript
/** The authId of the app's own users row. Better Auth never issues it, so no session reaches that row. */
export const SYSTEM = "system";

/** The app itself, holding the Owner policy. */
export async function systemActor(ctx: QueryCtx): Promise<Viewer> {
  const user = (await ctx.db.query("users").withIndex("by_authId", (q) => q.eq("authId", SYSTEM)).unique())!;
  const grant = builtInGrant(user._id, OWNER);
  return { user, membership: null, grants: [grant], permissions: grant.permissions };
}
```

## Custom and personal policies

An app adds these when owners need to tailor access. Each person then holds grant rows instead of a role, and each grant names a built-in, custom, or personal policy. The gateway, `reaches`, `authorize`, `refusal`, and `applyChange` stay as they are. `loadGrants`, `activeOwners`, the change validator, and `planChange` grow.

To move an app from the simplest setup, write one `grants` row per membership from its `role`, switch to the functions below, then drop `role` and its index in a later deploy.

### Data

```typescript
// schema.ts additions
policies: defineTable({
  workspaceId: v.id("workspaces"),
  kind: v.union(v.literal("custom"), v.literal("personal")),
  name: v.optional(v.string()),                 // custom: the name screens show
  baseBuiltIn: v.optional(builtInValidator),    // the base, when it is built in,
  basePolicyId: v.optional(v.id("policies")),   // or when it is a custom policy
  added: v.array(v.string()),                   // what the base lacks, or a plain custom policy's whole list
  removed: v.array(v.string()),                 // what it takes from the base
})
  .index("by_workspaceId_kind", ["workspaceId", "kind"])
  .index("by_basePolicyId", ["basePolicyId"]),

grants: defineTable({
  workspaceId: v.id("workspaces"),
  userId: v.id("users"),
  builtIn: v.optional(builtInValidator),        // a built-in policy,
  policyId: v.optional(v.id("policies")),       // or a custom or personal one
  limited: v.boolean(),                         // reaches only the records in its grantRecords rows
  endsAt: v.optional(v.number()),
})
  .index("by_workspaceId_userId", ["workspaceId", "userId"])
  .index("by_workspaceId_builtIn", ["workspaceId", "builtIn"])
  .index("by_policyId", ["policyId"]),

grantRecords: defineTable({
  grantId: v.id("grants"),
  recordId: v.string(),                         // a project's id, or one record's
})
  .index("by_grantId_recordId", ["grantId", "recordId"])
  .index("by_recordId", ["recordId"]),
```

- Record limits get their own table, because an index can't cover an array of ids. `by_recordId` answers who can reach a project, for its sharing screen.
- `limited` stays true when a grant's last limit row goes, so removing its last record never widens it to every record.
- Policies store permissions as strings, and every read checks them against the catalog. A permission the catalog drops, or makes owner-only, stops counting everywhere at once.
- Custom and personal policies share one shape. A personal policy always has a base. A custom policy may have one, and with none it gives its `added` list.
- A base is a built-in policy other than Owner, or a custom policy, never a personal one. It is set when the row is made and never changes, so no chain can loop back on itself.
- A based custom policy sits at most `MAX_CUSTOM_DEPTH`, two, based policies deep, checked when it is saved. A personal policy adds one more level, so resolving reads at most four policy rows.

### Loading grants

`loadGrants` now reads the member's grant rows. A grant past its `endsAt` gives nothing. A based policy resolves against its base as the base is now, through every level, so a later change to a base reaches everyone built on it.

```typescript
/** The member's grants that haven't ended, each resolved against its policy as it is now. */
export async function loadGrants(ctx: QueryCtx | MutationCtx, membership: Doc<"memberships">): Promise<HeldGrant[]> {
  const now = Date.now();
  const rows = await ctx.db.query("grants")
    .withIndex("by_workspaceId_userId", (q) => q.eq("workspaceId", membership.workspaceId).eq("userId", membership.userId))
    .collect();
  return Promise.all(rows.filter((g) => g.endsAt === undefined || g.endsAt > now).map(async (g) => {
    const limits = g.limited
      ? new Set((await ctx.db.query("grantRecords").withIndex("by_grantId_recordId", (q) => q.eq("grantId", g._id)).collect()).map((r) => r.recordId))
      : null;
    return { id: g._id, builtIn: g.builtIn ?? null, ...(await resolvePolicy(ctx, g)), limits, endsAt: g.endsAt ?? null };
  }));
}

/** How many based custom policies a chain may stack. A personal policy adds one more level. */
export const MAX_CUSTOM_DEPTH = 2;

type PolicyRef = { builtIn?: BuiltIn; policyId?: Id<"policies"> };
type Resolved = { policy: string; customized: boolean; permissions: Set<Permission>; broken?: true };
const broken = (): Resolved => ({ policy: "", customized: false, permissions: new Set(), broken: true });
const baseOf = (row: Doc<"policies">): PolicyRef => ({ builtIn: row.baseBuiltIn, policyId: row.basePolicyId });
const hasBase = (row: Doc<"policies">) => row.baseBuiltIn !== undefined || row.basePolicyId !== undefined;

/** A policy as it is now: its screen name, whether it is personal, and what it gives. */
export async function resolvePolicy(ctx: QueryCtx | MutationCtx, ref: PolicyRef, level = 0): Promise<Resolved> {
  if (ref.builtIn) return { policy: ref.builtIn as string, customized: false, permissions: new Set<Permission>(BUILT_IN[ref.builtIn]) };
  const row = ref.policyId && (await ctx.db.get(ref.policyId));
  // A missing row, or a chain longer than saving allows, gives nothing, and so does every policy built on it.
  // The level also stops a loop written straight to the database.
  if (!row || level > MAX_CUSTOM_DEPTH + 1) return broken();
  const base = hasBase(row) ? await resolvePolicy(ctx, baseOf(row), level + 1) : null;
  if (base?.broken) return broken();
  const permissions = withDiff(base?.permissions ?? [], row);
  return row.kind === "personal"
    ? { policy: base?.policy ?? "", customized: true, permissions }
    : { policy: row.name ?? "", customized: false, permissions };
}

/** How many based policies a chain stacks, the named one included: 0 for a built-in policy or a custom one with no base. */
export async function depthOf(ctx: QueryCtx, ref: PolicyRef, level = 0): Promise<number> {
  const row = ref.builtIn || !ref.policyId ? null : await ctx.db.get(ref.policyId);
  if (!row || !hasBase(row)) return 0;
  return level > MAX_CUSTOM_DEPTH + 1 ? Infinity : 1 + (await depthOf(ctx, baseOf(row), level + 1));
}

/** Everyone a custom policy reaches: people whose grants hold it, and people on every policy built on it, through every level. */
export async function holdersOf(ctx: QueryCtx, policyId: Id<"policies">): Promise<Set<Id<"users">>> {
  const people = new Set<Id<"users">>();
  const now = Date.now();
  let level: Id<"policies">[] = [policyId];
  for (let depth = 0; level.length > 0 && depth <= MAX_CUSTOM_DEPTH + 1; depth++) {
    const next: Id<"policies">[] = [];
    for (const id of level) {
      const grants = await ctx.db.query("grants").withIndex("by_policyId", (q) => q.eq("policyId", id)).collect();
      for (const g of grants) if (g.endsAt === undefined || g.endsAt > now) people.add(g.userId);
      const built = await ctx.db.query("policies").withIndex("by_basePolicyId", (q) => q.eq("basePolicyId", id)).collect();
      next.push(...built.map((p) => p._id));
    }
    level = next;
  }
  return people;
}

/** Owners are active members with an Owner grant, which has no record limits and no end. */
export async function activeOwners(ctx: QueryCtx, workspaceId: Id<"workspaces">): Promise<Set<Id<"users">>> {
  const grants = (await ctx.db.query("grants")
    .withIndex("by_workspaceId_builtIn", (q) => q.eq("workspaceId", workspaceId).eq("builtIn", OWNER))
    .collect()).filter((g) => !g.limited && g.endsAt === undefined);
  const active = await Promise.all(grants.map(async (g) => (await membershipOf(ctx, workspaceId, g.userId))?.status === "active"));
  return new Set(grants.filter((_, i) => active[i]).map((g) => g.userId));
}
```

`loadGrants` reads a limited grant's records up front, so `authorize` stays synchronous and a call without `await` can't skip the check. Keep each grant's limits to a few hundred records, since every request reads them. When every grant that gives an action is limited, a list query reads each named record's rows through an index, rather than the whole workspace.

`Date.now()` in a query is the time the query ran, and Convex doesn't rerun a query as time passes. So `loadGrants` holds the end on every request, and the access-change function also schedules `endGrant` at `endsAt`. That job revokes the grant, and the write reruns every query that read it.

### The access-change function grows

```typescript
// convex/lib/changes.ts
const reach = { limits: v.optional(v.array(v.string())), endsAt: v.optional(v.number()) };
const policyRef = v.object({ builtIn: v.optional(builtInValidator), policyId: v.optional(v.id("policies")) });

export const changeValidator = v.union(
  v.object({ kind: v.literal("grant"), userId: v.id("users"), builtIn: v.optional(builtInValidator), policyId: v.optional(v.id("policies")), ...reach }),
  v.object({ kind: v.literal("revoke"), grantId: v.id("grants") }),
  v.object({ kind: v.literal("reach"), grantId: v.id("grants"), ...reach }),
  v.object({ kind: v.literal("toggle"), grantId: v.id("grants"), permission: v.string(), on: v.boolean() }),
  v.object({ kind: v.literal("reset"), grantId: v.id("grants") }),
  v.object({ kind: v.literal("savePolicy"), grantId: v.id("grants"), name: v.string() }),
  v.object({ kind: v.literal("definePolicy"), policyId: v.optional(v.id("policies")), base: v.optional(policyRef), name: v.string(), permissions: v.array(v.string()) }),
  v.object({ kind: v.literal("deletePolicy"), policyId: v.id("policies") }),
  v.object({ kind: v.literal("status"), userId: v.id("users"), status: v.union(v.literal("active"), v.literal("suspended")) }),
);
export type Change = Infer<typeof changeValidator>;

/** The permission each kind needs before its plan is worked out. The guard then checks what the plan touches. */
export const NEEDS: Record<Change["kind"], Action> = {
  grant: "members.manage", revoke: "members.manage", reach: "members.manage", toggle: "members.manage",
  reset: "members.manage", status: "members.manage",
  savePolicy: "policies.manage", definePolicy: "policies.manage", deletePolicy: "policies.manage",
};
```

`changeAccess` checks `scopeOf(ctx.viewer.permissions, NEEDS[change.kind])` and refuses with `You don't have access to this` before it plans. `planChange` switches on the kind:

| Kind | What its plan does |
|---|---|
| `grant` | Adds a grant of a built-in policy, or of a custom policy in this workspace, with its record limits and end. An Owner grant takes no limits and no end. The write inserts the `grantRecords` rows and schedules `endGrant` at the end. |
| `revoke` | Deletes the grant, its `grantRecords` rows, and its personal policy. It checks the grant's workspace, and it accepts a grant that has ended, which is how `endGrant` removes one. An ended grant still goes in `before`, so the guard and the audit row see it. |
| `reach` | Replaces a grant's record limits and end, and schedules `endGrant` at a new end. An Owner grant takes no limits and no end here either. |
| `toggle`, `reset` | A personal edit, below. |
| `savePolicy` | Turns the grant's personal policy into a named custom policy, in place, as below. |
| `definePolicy` | Creates a custom policy, with or without a base, or edits one in this workspace. A base is a built-in policy other than Owner, or a custom policy in this workspace, and `depthOf` refuses a chain deeper than `MAX_CUSTOM_DEPTH`. An edit never changes the base. The editor sends the permissions the policy should give, and `reshape` stores them as differences from the base. Its effects list the grants of everyone `holdersOf` finds. |
| `deletePolicy` | Deletes a custom policy in this workspace that no grant holds and no policy builds on. A policy in use is refused. |
| `status` | Suspends or restores a member. Its effect's status changes, which touches every grant they hold. |

Every kind that names a policy checks that it is a custom policy in this workspace. A personal policy is reached only through its own grant, so no change gives it to someone else or edits it as a custom policy. A grant past its end can't be changed, only revoked. Each plan reads the target's grants with `loadGrants`, whatever their membership's status, so a suspended member's grants still get every check.

### Personal edits

The first edit moves the person to a personal policy, and the edit that leaves no differences moves them back to the base. Nothing needs naming first.

```typescript
// convex/access/plan.ts, inside planChange's switch
case "toggle": {
  if (!isPermission(change.permission)) throw notFound();
  const p = change.permission;
  return planPersonal(ctx, workspaceId, change.grantId, (base, diff) => toggle(base, diff, p, change.on), [p]);
}
case "reset":
  return planPersonal(ctx, workspaceId, change.grantId, () => ({ added: [], removed: [] }), []);

// convex/access/plan.ts, beside planChange
/** A grant in this workspace that hasn't ended. Every kind but revoke reads its grant through it. */
async function liveGrant(ctx: QueryCtx, workspaceId: Id<"workspaces">, grantId: Id<"grants">) {
  const grant = await ctx.db.get(grantId);
  if (grant?.workspaceId !== workspaceId || (grant.endsAt !== undefined && grant.endsAt <= Date.now())) throw notFound();
  return grant;
}

/** One personal edit to one grant. The grant keeps its record limits and end. */
async function planPersonal(
  ctx: MutationCtx, workspaceId: Id<"workspaces">, grantId: Id<"grants">,
  edit: (base: ReadonlySet<Permission>, diff: Diff) => Diff, stored: string[],
): Promise<Plan> {
  const grant = await liveGrant(ctx, workspaceId, grantId);
  if (grant.builtIn === OWNER) throw refuse("An owner's access can't be customized", { action: "access.change", recordId: grantId });
  const held = grant.policyId ? await ctx.db.get(grant.policyId) : null;
  const mine = held?.kind === "personal" ? held : null;
  const baseRef = mine ? baseOf(mine) : { builtIn: grant.builtIn, policyId: grant.policyId };
  const base = await resolvePolicy(ctx, baseRef);
  const next = edit(base.permissions, { added: mine?.added ?? [], removed: mine?.removed ?? [] });
  const membership = (await membershipOf(ctx, workspaceId, grant.userId))!;
  const before = await loadGrants(ctx, membership);
  const after = before.map((g) => (g.id === grant._id ? { ...g, customized: true, permissions: withDiff(base.permissions, next) } : g));
  return {
    effects: [{ userId: grant.userId, status: { before: membership.status, after: membership.status }, before, after }],
    stored: [...stored, ...next.added],
    owners: await activeOwners(ctx, workspaceId),
    write: async (ctx) => {
      if (next.added.length === 0 && next.removed.length === 0) {
        // No differences remain, so the person holds the base again.
        await ctx.db.patch(grant._id, { builtIn: baseRef.builtIn, policyId: baseRef.policyId });
        if (mine) await ctx.db.delete(mine._id);
      } else if (mine) {
        await ctx.db.patch(mine._id, next);
      } else {
        const policyId = await ctx.db.insert("policies", { workspaceId, kind: "personal", baseBuiltIn: baseRef.builtIn, basePolicyId: baseRef.policyId, ...next });
        await ctx.db.patch(grant._id, { builtIn: undefined, policyId });
      }
    },
  };
}
```

The toggled permission goes in `stored`, so an owner-only one is refused whether it is turned on or off. A removal only takes what the base gives, because `withDiff` removes it from this grant alone. Another grant that gives the same permission keeps giving it. A personal policy can sit on a based custom policy, and `MAX_CUSTOM_DEPTH` already leaves room for it, so a personal edit is never refused for depth.

### Saved policies stay linked

Saving a personal policy turns its row into a custom policy. The row keeps its base and its differences, and the person's grant already points at it, so their access doesn't change. Everyone later given the policy gets additions to its base, unless the policy removed them.

```typescript
// convex/access/plan.ts, inside planChange's switch
case "savePolicy": {
  const grant = await liveGrant(ctx, workspaceId, change.grantId);
  const row = grant.policyId ? await ctx.db.get(grant.policyId) : null;
  if (row?.kind !== "personal") throw notFound();
  if ((await depthOf(ctx, { policyId: row._id })) > MAX_CUSTOM_DEPTH) {
    throw refuse("That policy builds on too many others to save", { action: "access.change", recordId: row._id });
  }
  const membership = (await membershipOf(ctx, workspaceId, grant.userId))!;
  const grants = await loadGrants(ctx, membership);
  return {
    effects: [{ userId: grant.userId, status: { before: membership.status, after: membership.status }, before: grants, after: grants }],
    stored: row.added,
    owners: await activeOwners(ctx, workspaceId),
    write: async (ctx) => { await ctx.db.patch(row._id, { kind: "custom", name: change.name }); },
  };
}
```

The guard treats a based custom policy like any other. Its additions go in `stored`, so an owner-only one is refused, and its effects carry every grant it reaches, so the editor must hold all they give.

```typescript
// convex/access/internalMutations.ts
/** Runs at a grant's end. A reach change can move the end, so it reads the grant's current endsAt first. */
export const endGrant = internalMutation({
  args: { grantId: v.id("grants") },
  handler: async (ctx, { grantId }) => {
    const grant = await ctx.db.get(grantId);
    if (!grant?.endsAt || grant.endsAt > Date.now()) return;
    const change = { kind: "revoke" as const, grantId };
    await applyChange(ctx, grant.workspaceId, await systemActor(ctx), change, await planChange(ctx, grant.workspaceId, change));
  },
});
```

### Screens

A query returns the person's grants as `HeldGrant`s, with each personal policy's stored differences. The access screen shows:

- each grant's policy name, with "customized" when it is personal, and its record limits and end
- each difference as added or removed, and "Reset to {base}", which sends `reset`
- for a removed permission that another grant still gives, that grant's name: `grants.filter((h) => h.id !== g.id && covers(h.permissions, p)).map((h) => h.policy)`
- a switch for each grantable permission, owner-only ones locked, and no switches on an Owner grant
- "Save as policy", for an owner, which asks for a name and sends `savePolicy`
- the custom-policy editor, with its base, each difference, and how many people a save reaches: `(await holdersOf(ctx, policyId)).size`
- each pending owner change, to every owner, with Confirm for each owner but the requester

## Tokens

An API or MCP token row stores `userId`, `workspaceId`, and `scopes: Permission[]`. Its builder resolves the viewer as above, then narrows each grant: `grants.map((g) => ({ ...g, permissions: new Set([...g.permissions].filter((p) => covers(token.scopes, p))) }))`, and rebuilds `permissions` from them. Each grant keeps its record limits and end, so a token can narrow a person's access and never widen it.

## Tests: `convex/authorization.test.ts`

All with `convex-test`:

1. **Coverage.** Load every module with `import.meta.glob`, list each exported function whose `isPublic` is true, and fail when one is missing from the call table below or from the public allowlist, each allowlist entry with its reason. Read each source file and fail when anything other than `lib/functions.ts` imports `query`, `mutation`, or `action` from `_generated/server`.
2. **Catalog.** The Owner policy holds every permission, and no other built-in policy holds an owner-only one.
3. **Matrix.** A table with one entry per public function: its name, the action it needs, and a `run(caller, world)` that calls it. Seed one workspace with a member on each built-in policy, a suspended member, and a stranger who belongs to another workspace. For each entry and each built-in policy, expect success exactly when `scopeOf(BUILT_IN[policy], action)` is not null, and `You don't have access to this` otherwise. The stranger and the suspended member expect `Not found`, and signed-out calls expect `Sign in to continue`. Record rules get their own cases: a member editing their own task passes, and another member's task fails as not found.
4. **More callers, once the app has them.** A member on a plain custom policy expects its list. A member on a based custom policy, or on a personal policy, expects what `withDiff` gives for its base and differences. A member whose grant is limited to one project passes on a task in that project and gets not found on a task in another. A member whose only grant has ended expects `You don't have access to this`.
5. **Bases.**
   - A permission added to the base reaches the person: put a member on a personal policy based on a custom policy, add a permission to the custom policy with `definePolicy`, and expect the member to hold it.
   - A removal survives a change to the base: remove a permission from the member, edit the base, and expect it still missing.
   - A permission added to a base reaches people on a saved custom policy: save a member's personal policy, give the saved policy to a second member, add a permission to its base, and expect both to hold it.
   - A removal saved on a custom policy survives: remove a permission, save the personal policy, give it to a second member, edit the base, and expect both still without it.
   - Saving refuses a chain deeper than `MAX_CUSTOM_DEPTH`. `resolvePolicy` gives nothing for a longer chain or a loop written straight to the database, and returns.
   - `holdersOf` counts the people on a policy and on every policy built on it.
   - A removal never takes what another grant gives: remove a permission from one grant while a second grant gives it, expect the member to hold it, and expect the screen query to name the second grant.
   - An owner can't be customized: a `toggle` on an Owner grant is refused.
   - Turning a permission on and then off leaves the grant on its base, with no personal policy.
6. **Access changes.** One case per refusal: your own grants, a permission you don't hold, wider reach than yours, an owner-only permission in a custom or personal policy, and the last owner. The Owner policy is refused as a base. With two owners, adding a third, inviting one, and suspending one each wait for the second owner, and the requester can't confirm their own change. An Owner grant refuses record limits and an end.
7. **Property.** No sequence of access changes gives anyone a permission their granter lacked.

```typescript
import fc from "fast-check";

test("no sequence of access changes gives anyone more than their granter holds", async () => {
  await fc.assert(
    fc.asyncProperty(fc.array(stepArbitrary, { maxLength: 12 }), async (steps) => {
      const world = await seedWorld(); // owners, admins, and members on custom, personal, and limited grants
      for (const step of steps) {
        const before = await reachOfEveryone(world);           // per user: "permission@recordId", or "permission@*" unlimited
        const granter = before.get(world.requesterOf(step))!;  // the actor, or for a confirmation the owner who asked
        if (!(await world.run(step))) continue;                // a refused change changes nothing
        for (const [userId, reach] of await reachOfEveryone(world)) {
          for (const r of reach) if (!before.get(userId)?.has(r)) expect(covered(granter, r)).toBe(true);
        }
      }
    }),
    { numRuns: 100 },
  );
});

/** True when the granter holds the permission in `r` at its scope or wider, on every record or on r's record. */
const covered = (granter: Set<string>, r: string) => {
  const [p, at] = r.split("@");
  return [...granter].some((g) => {
    const [q, gAt] = g.split("@");
    return covers([q as Permission], p as Permission) && (gAt === "*" || gAt === at);
  });
};
```

`.own` and `.assigned` reach the holder's own records, so a granter who holds `tasks.edit.own` may give it, and `reachOfEveryone` encodes it like any other permission. `stepArbitrary` draws an actor from the seeded people and a change of any kind, with ids from the seeded world. Some steps confirm a pending change as a random owner.

Since the matrix's expectations come from the catalog, a pull request that changes who can do what shows it as a diff of `permissions.ts`, and the matrix proves the code follows.
