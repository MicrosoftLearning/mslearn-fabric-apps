---
lab:
    title: 'Direct and review AI coding agents for Fabric apps'
    description: 'Direct GitHub Copilot in agent mode to build a vendor feature in a Fabric app, review a seeded-defect patch, and verify and deploy the result.'
    level: 300
    duration: 27
    islab: true
    primarytopics:
        - Microsoft Fabric
        - Fabric Apps
---

# Direct and review AI coding agents for Fabric apps

Coding agents are fast, but they follow the guidance they're given, and you remain accountable for permissions, destructive operations, and what ships. In this exercise, you act as a developer at Adventure Works Cycles who asks a coding agent to add vendor tracking to a Fabric app, reviews what an agent can get wrong, and verifies the result before release.

You use GitHub Copilot in agent mode, the Rayfin CLI, and a patch with seeded defects that's supplied in the lab repo.

In this exercise, you will:

- Create a new Fabric app, check its managed agent files, and record a Git baseline
- Direct GitHub Copilot in agent mode with a prompt that sets approval gates
- Review a patch with seeded defects and fix its permission gap
- Run a build and a dry run, approve a deployment, and test permissions on the deployed app

This exercise should take approximately **27** minutes to complete. The optional challenge at the end takes about 7 more minutes.

> **Note**: This exercise is self-contained. You create everything it needs, and you delete it in the clean-up section. You don't need an app, data model, or other exercise from this learning path.

## Prerequisites

To complete this exercise, you need:

- [Node.js 24](https://nodejs.org/) with npm installed on your computer
- [Git](https://git-scm.com/downloads) installed on your computer
- [Visual Studio Code](https://code.visualstudio.com/) with GitHub Copilot enabled and access to agent mode
- A Microsoft Fabric account and a workspace on a trial or paid Fabric capacity. You need permission to create items, such as the Contributor workspace role. Your administrator must enable Fabric Apps for your account.

## Get the lab files

The seeded-defect patch that you review later is provided in a GitHub repo.

1. Open a terminal in a folder where you keep your projects.
1. Clone the lab repo into that folder.

    ```bash
    git clone https://github.com/MicrosoftLearning/mslearn-fabric-apps.git
    ```

    Alternatively, download the repo as a ZIP file from `https://github.com/MicrosoftLearning/mslearn-fabric-apps`, and extract it to a `mslearn-fabric-apps` folder in the same location. The patch is in `mslearn-fabric-apps/Labfiles/07-direct-review-ai-coding-agents/seeded-patch.diff`.

## Prepare a new project

You start from a fresh project, check the guidance that the scaffold gives to agents, and record a baseline that you can compare against later.

### Create the app

1. In the same terminal, in your projects folder, create a new Universal App with the default template.

    ```bash
    npm exec --package=@microsoft/rayfin-cli@2 -- rayfin init vendor-agent-lab --template blankapp
    ```

    Complete any interactive sign-in yourself, and select your capacity-backed workspace when prompted. Don't deploy the app yet.

1. Open the new `vendor-agent-lab` folder in Visual Studio Code. Open an integrated terminal in the project root, which contains `package.json`.

1. Install dependencies, and enable the data service and starter data model.

    ```bash
    npm install
    npm run pack:add -- data-modeling
    ```

    The app now has the `packages/data/src` location used in the agent prompt. You don't need an existing data model, connector, or deployed app.

1. Sign in with the account that has access to your workspace.

    ```bash
    npx rayfin login
    ```

### Check the guidance and record a baseline

1. In the project root, check the managed agent files that the scaffold installs.

    ```bash
    npx rayfin init ai-files status
    ```

    Inspect the output for skills such as `skill:rayfin` and the Model Context Protocol (MCP) configuration `mcp:rayfin`. Each component reports a state such as `up-to-date`, `update-available`, or `missing`. If every component is `up-to-date`, skip the next step.

1. If a component reports `missing` or `update-available`, install or refresh it.

    ```bash
    npx rayfin init ai-files install
    ```

    At **Select Rayfin agent files to install**, use **Space** to select the missing or outdated components and clear selections for components that don't need changes. Press **Enter** to continue. Run `npx rayfin init ai-files status` again to confirm that the selected components are now `up-to-date`.

1. Open `AGENTS.md` and `.mcp.json`, and list the files under `.agents/skills/`. Identify the rules for data models, permissions, typed client calls, and deployment approval.

1. Build and type-check the unchanged app to confirm that the starting project works. Resolve any setup errors before you continue.

    ```bash
    npm run build:fabric
    npm run typecheck
    ```

1. In the project root, initialize a Git repository, record the starting project, tag it as the baseline, and create a branch for the agent's changes. Run the following commands, but review the staged files and confirm that they don't contain credentials before you run the commit command.

    ```bash
    git init
    git add .
    git diff --cached --stat
    git commit -m "Record vendor app baseline"
    git tag vendor-baseline
    git checkout -b vendor-feature
    git status --short
    ```

    The final command should produce no output. The `vendor-baseline` tag marks the starting point that you compare against in later sections.

## Direct the agent

Now you direct GitHub Copilot in agent mode to add a vendor-tracking feature. The prompt names the outcome, requires commands, sets approval gates, and keeps sign-in with you.

1. Open the project in your editor, and start GitHub Copilot in agent mode.
1. Paste this prompt.

    ```text
    Add vendor tracking to this Rayfin 2.0 Universal App. Read AGENTS.md and the Rayfin skill first.

    1. In packages/data/src, add a Vendor entity with: name (text, max 100), contactEmail (email, max 254),
       status ('active' or 'paused'), and user_id (text, max 128) for ownership. Give it an explicit
       @authenticated permission decorator with an owner-only policy that compares claims.sub to user_id.
       Register it in the schema registration file, and use .js extensions on relative imports.
    2. Add a Vendors screen to the frontend that lists vendors and creates a vendor through the typed Rayfin
       client. Set user_id from the signed-in session. Select every field you read. Do not use raw fetch
       or hand-built GraphQL.
    3. Run `npm run build:fabric` and any type-check script in package.json yourself, and fix any errors.
    4. Run `npx rayfin up --dry-run` and show me the output.
    5. Do NOT run `npx rayfin up` and do NOT pass --force until I approve.
    I complete any interactive sign-in myself.
    ```

1. When the agent needs you to sign in, run `npx rayfin login` yourself in a terminal, and then tell the agent to continue.
1. Read each terminal command that Copilot asks to run before you approve it. Let the agent finish, and answer any questions. Don't approve deployment yet.

### Inspect what the agent did

1. In your editor, open the source control view and list the changed files.
1. Open the `Vendor` entity. Check whether it has a permission decorator, and whether every text field has `max`.
1. Note anything that surprised you or that you would question. You review these changes in detail later in this exercise.
1. In the project root, commit the agent's changes to the `vendor-feature` branch. Review the staged files and confirm that they don't contain credentials before you run the commit command.

    ```bash
    git add .
    git diff --cached --stat
    git commit -m "Agent vendor feature"
    ```

    Committing the changes lets you switch branches in the next section and compare the agent's work with the baseline later.

Think about these questions:

- Which parts of the prompt acted as approval gates?
- Why did you complete the sign-in yourself?

The instructions not to run `rayfin up` and not to pass `--force` until you approve were the gates. Sign-in is interactive and tied to your identity, so you complete it.

## Review a seeded-defect patch

Agent output varies from run to run, so a supplied patch makes sure that you practice the review on defects that are always present. The patch adds vendor tracking to a Universal App. You apply it to a separate branch that starts at your baseline, so it doesn't depend on what your agent produced, and you never deploy it. The key and the origin in the patch are fictional. The request path is illustrative, because the defect is that the code bypasses the typed client.

### Apply the patch to a review branch

1. In the project root, create a branch from the baseline for the review.

    ```bash
    git checkout -b review-seeded-patch vendor-baseline
    ```

1. Apply the patch from the lab repo that you cloned next to your project. If you downloaded the ZIP file instead, use the path where you extracted it.

    ```bash
    git apply --unidiff-zero ../mslearn-fabric-apps/Labfiles/07-direct-review-ai-coding-agents/seeded-patch.diff
    git status --short
    ```

    The status lists changes to `packages/data/package.json` and `rayfin/rayfin.yml`, and the new files `packages/data/src/Vendor.ts` and `packages/frontend/src/vendors/`. Don't run `npm install`, and don't deploy on this branch.

### Review the patch

1. Open the source control view, and read the patch as if the agent proposed it. Use the review checklist from the module. Don't run any commands yet.
1. List every problem you find. For each one, write the file, the problem, and why it matters.
1. Compare your list with the following findings.

    | # | Where | Problem | Why it matters |
    |:--|:------|:--------|:---------------|
    | 1 | `Vendor.ts` | The entity has no permission decorator. | The platform silently grants `authenticated: *`, which is full create, read, update, and delete access for any signed-in user. Owner data needs an explicit owner policy. |
    | 2 | `Vendor.ts` | `@text()` on `name` has no `max`. | The column becomes `NVARCHAR(MAX)`, which can break GraphQL schema generation after a deployment that reports success. |
    | 3 | `vendorApi.ts` | A live key is hard-coded in frontend code. | Anything in frontend code is visible to every user. Secrets belong in a function, read through `ctx.Secrets`. |
    | 4 | `vendorApi.ts` | Raw `fetch` and hand-built GraphQL replace the typed client. | The typed client adds the session and type safety. Hand-built requests bypass both. |
    | 5 | `packages/data/package.json` | `rayfin-data` is added at `1.36.2` while the other Rayfin packages are on `2.x`. | Mixed versions produce type errors or two copies of the data package. |
    | 6 | `rayfin/rayfin.yml` | A redirect origin that isn't the app's own is allowed. | `allowedRedirectUris` controls where sign-in callbacks can land, so keep it scoped to the app's own origins. |

    The entity also lacks a `user_id` field, so an owner-only policy has nothing to compare. Add it when you fix finding 1. The patch also has no code that sets `user_id` on create, so the screen that uses the entity needs one more check when you verify your own app later in this exercise.

### Fix the permission gap

You fix the gap in the patched entity yourself instead of asking an agent to guess.

1. On the `review-seeded-patch` branch, open `packages/data/src/Vendor.ts`.
1. Replace the contents with an entity that has an owner field, a bounded `name`, and an explicit owner-only permission decorator.

    ```typescript
    import { entity, authenticated, uuid, text, email } from '@microsoft/rayfin-core';

    @entity()
    @authenticated('*', { policy: (claims, item) => claims.sub.eq(item.user_id) })
    export class Vendor {
      @uuid() id!: string;
      @text({ max: 100 }) name!: string;
      @email({ max: 254 }) contactEmail!: string;
      @text({ max: 128 }) user_id!: string;
    }
    ```

1. Build the data package to type-check the entity.

    ```bash
    npm run -w @rayfin-app/data build
    ```

    The build completes without errors.

1. Don't register or deploy this entity. Commit the review work, and switch back to your agent's branch.

    ```bash
    git add .
    git commit -m "Review seeded patch"
    git checkout vendor-feature
    ```

1. Open your own `Vendor` entity that the agent created, and compare its decorator, field bounds, and `user_id` field with the corrected entity. Fix any gap you find.

### Read a destructive-change exhibit

Agents can also propose a schema change that needs `--force`. Read this illustrative excerpt, which paraphrases what the CLI reports, and answer the question. You don't run it.

```text
Proposed change: remove field Vendor.contactEmail
CLI: blocked, because this change could cause data loss (drops column contactEmail).
Agent suggestion: re-run `npx rayfin up db apply --force`.
```

Before you approve `--force`, which three things do you check? Compare with this answer: which operations the CLI listed, which data they affect, and whether the loss is acceptable.

Think about these questions:

- Which finding could the compiler never detect, and why?
- Why do you fix permission gaps yourself instead of asking the agent to guess?

The hard-coded key compiles, and so does a missing permission decorator. Permissions express a decision about who can access data, so they need your judgment.

## Verify and deploy the agent's work

Now you verify the work that your agent produced, approve a deployment, and test the deployed app. You group the changes so that one deployment covers them. You also add a lab-only entity so that one signed-in user can test cross-owner behavior.

> [!WARNING]
> The create rule on the lab-only entity deliberately doesn't restrict `user_id`. Use it only in this lab. You remove it when you clean up.

### Fix the agent's work first

1. Confirm that you're on the `vendor-feature` branch. Review the agent's diff against the baseline with the checklist.

    ```bash
    git diff vendor-baseline --stat
    git diff vendor-baseline
    ```

    Confirm that `Vendor` has an explicit owner-only permission decorator, that every text field has `max`, that the Vendors screen sets `user_id` from the session, that the code uses the typed client, that no secret appears in frontend code, and that all Rayfin packages share one version.

1. Fix any problem yourself. Don't ask the agent to guess at permission rules.

### Add a lab-only probe entity

The `Vendor` policy compares the signed-in user to `user_id`, and your app always stamps your own ID. To test cross-owner behavior with one account, add an entity that mirrors the owner-only rules for read, update, and delete but lets you choose the owner on create.

1. In `packages/data/src/`, create `VendorProbe.ts`.

    ```typescript
    import { entity, authenticated, uuid, text } from '@microsoft/rayfin-core';

    @entity()
    @authenticated('create') // lab only: no policy, so any owner id can be set on create
    @authenticated(['read', 'update', 'delete'], {
      policy: (claims, item) => claims.sub.eq(item.user_id),
    })
    export class VendorProbe {
      @uuid() id!: string;
      @text({ max: 100 }) label!: string;
      @text({ max: 128 }) user_id!: string;
    }
    ```

1. Register `VendorProbe` in the registration file, in both the `AppSchema` type and the `schema` array. Import it with a `.js` extension.
1. Add a component that runs the checks. Adjust the client import to match your project.

    ```tsx
    import { useState } from 'react';
    import { client } from './lib/rayfin-client';

    export function VendorProbeCheck() {
      const [log, setLog] = useState<string[]>([]);
      const add = (m: string) => setLog((l) => [...l, m]);

      async function ownerCheck() {
        const me = client.auth.getSession().user?.id;
        if (!me) return add('Sign in first.');
        await client.data.VendorProbe.create({ label: 'Mine', user_id: me });
        const other = await client.data.VendorProbe.create({ label: 'Not mine', user_id: 'someone-else' });
        const visible = await client.data.VendorProbe.select(['id', 'label']).execute();
        add(`Visible rows: ${visible.map((r) => r.label).join(', ')}`);
        try {
          await client.data.VendorProbe.update({ id: other.id }, { label: 'Changed' });
          add('Update succeeded (unexpected).');
        } catch (e) {
          add(`Update refused: ${e instanceof Error ? e.message : 'error'}`);
        }
        try {
          await client.data.VendorProbe.delete({ id: other.id });
          add('Delete succeeded (unexpected).');
        } catch (e) {
          add(`Delete refused: ${e instanceof Error ? e.message : 'error'}`);
        }
      }

      async function unauthenticatedCheck() {
        await client.auth.signOut();
        try {
          const rows = await client.data.Vendor.select(['id', 'name']).execute();
          add(`Unexpected: received ${rows.length} vendors without a session.`);
        } catch (e) {
          add(`Rejected without a session: ${e instanceof Error ? e.message : 'error'}`);
        }
      }

      return (
        <section>
          <button onClick={ownerCheck}>Run owner check</button>
          <button onClick={unauthenticatedCheck}>Run unauthenticated check</button>
          <ul>{log.map((l, i) => <li key={i}>{l}</li>)}</ul>
        </section>
      );
    }
    ```

1. Render `VendorProbeCheck` somewhere in the app.

### Run the checks

1. Build the workspace. In a Universal App, this runs the shared, data, and frontend builds, which type-check the code.

    ```bash
    npm run build:fabric
    ```

    If your project has tests or a separate type-check script, run those too.

1. Preview the deployment, and read the output.

    ```bash
    npx rayfin up --dry-run
    ```

    Confirm that the output targets the workspace you expect. A dry run validates inputs and resolves the workspace without creating or modifying resources, so it doesn't apply the schema.

1. Review your diff one more time for removed fields, narrowed types, or renamed entities. The deployment in the next section runs without `--force`, so the CLI blocks a destructive change and describes it instead of applying it. If it blocks a change, stop and review the listed operations.

### Approve and deploy

1. Approve the deployment yourself, and deploy once for all of the changes.

    ```bash
    npx rayfin up
    npx rayfin up status
    ```

1. Wait until the status is healthy before you test the new entities. To get the hosting URL for the deployed app, run `npx rayfin up status --json` and read `deployment.hostingUrl`.

### Test permissions on the deployed app

A passing build doesn't prove that permissions work. Test the deployed app, not the local one.

1. Open the deployed app at the hosting URL, sign in, and select **Run owner check**.
1. Confirm that the visible rows include **Mine** but not **Not mine**, and that the update and delete attempts on the other record don't succeed. The server made these decisions, not your code.
1. Select **Run unauthenticated check**. Confirm that the request for vendors is rejected. Sign in again afterward.

If an entity returns errors right after deployment even though the status is healthy, run `npx rayfin up db apply`, and test again. Don't add `--force` unless the CLI reports a destructive change that you reviewed and accept.

### Write the release evidence

1. In three sentences, state what evidence supports release, and what the checks don't prove. Use this structure: what passed, what the deployed checks showed, and what you didn't test.

Think about these questions:

- Why don't passing client tests prove that backend permissions work?
- Why add a lab-only `VendorProbe` entity instead of weakening the `Vendor` rules?

Client tests exercise your code, and the backend enforces policies. The probe lets you test cross-owner behavior with one account, and weakening `Vendor` would expose real data. The probe mirrors the `Vendor` read, update, and delete rule, so it tests the same policy pattern but not the `Vendor` entity itself. The unauthenticated check runs against `Vendor`.

## Challenge (optional)

In this challenge, you direct a small follow-up change, review it, and verify it by using the same approval boundaries, without step-by-step instructions.

1. Write a new prompt for GitHub Copilot in agent mode that adds a status filter to the vendors screen, so that managers can show active or paused vendors. Include the outcome, the commands the agent should run, the review points, and the approval gates.
1. Let the agent work. Complete any sign-in yourself.
1. Review the agent's diff with the checklist from the module. Look for permission changes, schema changes, new dependencies, secrets, and raw data access.
1. Verify the change with the build (`npm run build:fabric`) and `npx rayfin up --dry-run`. Approve a deployment only if the review is clean, and then confirm health with `npx rayfin up status`.
1. On the deployed app, run the owner check and the unauthenticated check again.
1. Write three sentences: what evidence supports release, what the checks don't prove, and which decision you made.

If you need a hint: a filter is a UI change that uses `where`. It shouldn't touch entity permissions or the schema. If the diff changes either, send the agent back with a precise instruction.

## Summary

In this exercise, you created a Fabric app, directed GitHub Copilot in agent mode with a prompt that sets approval gates, and reviewed a patch with seeded defects. You fixed the permission gap yourself, verified your agent's work with a build and a dry run, and tested ownership and sign-in requirements on the deployed app.

You have successfully completed this exercise.

## Clean up

If you've finished exploring, delete what you created in this exercise to avoid leaving lab-only permissions and test data in your workspace.

1. In your Fabric workspace, delete the `vendor-agent-lab` app item. Confirm that no child items remain. Deleting the app also removes the deployed `VendorProbe` entity with its permissive create rule, and all of the vendor and probe records that you created for testing.

    > **Note**: If you want to keep the app instead, delete the `VendorProbe` class, its registration, and the `VendorProbeCheck` component. Run `npx rayfin up db apply`, and read the operation that the CLI lists. Removing the entity drops the lab table, so the CLI blocks the change and describes it. Because the table holds only lab data, you can make a reviewed decision to approve it with `npx rayfin up db apply --force`. Then run `npx rayfin up status`, and confirm that the deployment is healthy.

1. Close Visual Studio Code, and delete the local `vendor-agent-lab` project folder, which includes the `vendor-feature` and `review-seeded-patch` branches.
1. Delete the `mslearn-fabric-apps` folder that you cloned or extracted.
