---
lab:
    title: 'Design and evolve an app data model'
    description: 'Define entities and a relationship in TypeScript for a Fabric app, apply the schema, and evolve the model without losing data.'
    level: 300
    duration: 29
    islab: true
    primarytopics:
        - Microsoft Fabric
        - Fabric Apps
---

# Design and evolve an app data model

In this exercise, you build the data model for the Adventure Works Cycles issue-reporting tool, a shared app that store staff use to report product-quality issues. You scaffold a Fabric app with the Rayfin CLI, define `Issue` and `Store` entities in TypeScript, and relate them. You then apply the schema to a SQL database in Fabric and show seeded records in the app.

Then requirements change. You add an optional field and confirm that existing records remain. Next, you attempt a rename and read the CLI's data-loss warning, and you stop without approving it.

In this exercise, you:

- Scaffold a Fabric app and enable the data service
- Define an `Issue` entity with bounded fields and an explicit permission decorator
- Relate issues to stores, register the entities, and apply and verify the schema
- Add an optional field and stop at a destructive rename

This exercise should take approximately **29** minutes to complete.

> **Note**: This exercise is self-contained. You create everything it needs, and you remove it again in the last section. No other exercise or module is required.

## Prerequisites

To complete this exercise, you need:

- A Microsoft Fabric workspace that's assigned to a Fabric trial or paid capacity, and permission to deploy to it
- A tenant in which a Fabric administrator enabled Fabric Apps
- [Node.js](https://nodejs.org/) 24 installed on your local machine
- A code editor, such as [Visual Studio Code](https://code.visualstudio.com/)
- Working knowledge of TypeScript classes and decorators

> **Tip**: A trial capacity allows only a few SQL databases. Use one app for the whole exercise, and complete the **Clean up** section when you finish.

## Scaffold the project

You need a Universal App project that you can sign in from. Scaffold the default template and sign in to Fabric.

1. Open a terminal in a folder where you want to create the project.
1. Scaffold the default template. On Windows PowerShell, use `npm.cmd` instead of `npm` if the `--template` flag doesn't reach the tool.

    ```bash
    npm create @microsoft/rayfin@latest issue-tracker -- --template blankapp
    cd issue-tracker
    npm install
    ```

1. Sign in to Fabric. A browser window opens for Microsoft Entra sign-in.

    ```bash
    npx rayfin login
    ```

## Enable the data service

The `data-modeling` capability pack turns on the data service and adds a starter entity that you can use as a reference.

1. In the project root, run the `data-modeling` capability pack.

    ```bash
    npm run pack:add -- data-modeling
    ```

    The command turns on the data service in `rayfin/rayfin.yml`, adds a starter `Item` entity, and registers it. Your output looks similar to this example:

    ```output
    > issue-tracker@0.0.0 pack:add
    > node scripts/scaffold.mjs data-modeling


    > Scaffolding pack: data-modeling
      Rayfin data service: turns the database on and plants a starter entity with owner-scoped access, so an agent edits a working schema instead of inventing one.
      - rayfin.yml: data.enabled = true
      - rayfin.yml: data.dialect = mssql
      - package.json composed script: build
      - package.json composed script: build:fabric
      - package.json: 0 dependency change(s)
      - copied 3 file(s)

    (pack declares no dependencies - skipping install)

    [done] Pack ready. Next, read these skills as you build:
      -> .agents/skills/crud-ui/SKILL.md
      -> .agents/skills/app-design/SKILL.md
    ```

1. Open `packages/data/src/Item.ts`. Notice the `@role('authenticated', '*', ...)` decorator with a `policy`, and the `owner_id` field that the policy compares to the signed-in user.
1. Open `packages/data/src/index.ts` and find the `schema` array. Open `packages/shared/src/index.ts` and find `ItemRecord` and `UniversalAppSchema`. You extend both files in the next sections.

## Define the Issue entity

Each class that you mark with `@entity()` becomes a table in the app's SQL database. The permission decorator states who can reach the entity, and an owner-scoped policy lets each staff member see only their own reports.

1. In `packages/data/src/`, create `Issue.ts` with the following code.

    ```typescript
    import {
      entity,
      authenticated,
      uuid,
      text,
      int,
      date,
      set,
    } from '@microsoft/rayfin-core';

    @entity()
    @authenticated('*', {
      policy: (claims, item) => claims.sub.eq(item.owner_id),
    })
    export class Issue {
      @uuid() id!: string;
      @text({ max: 200 }) title!: string;
      @text({ max: 2000, optional: true }) description?: string;
      @set('low', 'medium', 'high') severity!: 'low' | 'medium' | 'high';
      @int({ min: 1, default: 1 }) unitsAffected!: number;
      @date() reportedOn!: Date;
      @text({ max: 200 }) owner_id!: string;
    }
    ```

1. In `packages/data/src/index.ts`, import `Issue` with a `.js` extension and add it to the `schema` array. Keep the existing lines.

    ```typescript
    import { Issue } from './Issue.js';

    export const schema = [Item, Issue];
    ```

1. In `packages/shared/src/index.ts`, add a record type for `Issue` and add it to `UniversalAppSchema`. The frontend imports this file, so it doesn't import the decorated classes.

    ```typescript
    export interface IssueRecord {
      id: string;
      title: string;
      description?: string;
      severity: 'low' | 'medium' | 'high';
      unitsAffected: number;
      reportedOn: Date;
      owner_id: string;
    }

    export type UniversalAppSchema = {
      Item: ItemRecord;
      Issue: IssueRecord;
    };
    ```

## Check that the model compiles

Compile the data package to catch mistakes before you change the database.

1. Build the data package from the project root.

    ```bash
    npm run build -w @rayfin-app/data
    ```

1. If the build reports `TS2835`, a relative import is missing its `.js` extension. Fix it and build again.

The build finishes without errors. Nothing changes in the database yet, because you apply the model in a later section.

## Add the Store entity and the relationship

Each issue belongs to a store. You add a `Store` entity and relate it to `Issue` with a one-to-many relationship.

1. In `packages/data/src/`, create `Store.ts`. Store records are shared reference data, so the entity grants access to every signed-in user.

    ```typescript
    import { entity, authenticated, uuid, text, many } from '@microsoft/rayfin-core';
    import { Issue } from './Issue.js';

    @entity()
    @authenticated('*')
    export class Store {
      @uuid() id!: string;
      @text({ max: 100 }) name!: string;
      @many(() => Issue) issues?: Issue[];
    }
    ```

    > **Note**: This permission setting is for the exercise only. In a real app, review who needs to create, update, and delete store records and replace the permission decorator accordingly.

1. In `Issue.ts`, add `one` to the `@microsoft/rayfin-core` import and import `Store`. Then add the foreign key and the relationship inside the `Issue` class.

    ```typescript
    import { Store } from './Store.js';

    // inside the Issue class
    @uuid({ optional: true }) store_id?: string;
    @one(() => Store, { optional: true }) store?: Store;
    ```

1. In `packages/data/src/index.ts`, import `Store` and add it to the `schema` array.

    ```typescript
    import { Store } from './Store.js';

    export const schema = [Item, Issue, Store];
    ```

1. In `packages/shared/src/index.ts`, add the `Store` record type, add the relationship to `IssueRecord`, and add `Store` to `UniversalAppSchema`.

    ```typescript
    export interface StoreRecord {
      id: string;
      name: string;
      issues?: IssueRecord[];
    }

    // add these two properties to IssueRecord
    //   store_id?: string;
    //   store?: StoreRecord;

    export type UniversalAppSchema = {
      Item: ItemRecord;
      Issue: IssueRecord;
      Store: StoreRecord;
    };
    ```

## Apply the schema and verify

Defining and registering a class doesn't change the database. Applying the schema does.

1. Deploy the changes. The first deployment creates the app item and its SQL database in your workspace, which can take a few minutes. If the CLI asks for a workspace, select the one you use for this exercise.

    ```bash
    npx rayfin up
    ```

    If the CLI reports a compile error, fix it and run the command again. A `TS2835` error means a relative import is missing `.js`.

1. Check the deployment state.

    ```bash
    npx rayfin up status
    ```

    Wait until the deployment is healthy before you read the new entities in the app.

1. In the Fabric portal, open your workspace and confirm that the app item and its SQL database child item exist. Don't change the database there.

## Seed records and show them in the app

The template already includes a sign-in gate and a configured Rayfin client. You add a small component that creates sample records and lists them. A policy checks ownership but doesn't fill in the owner, so your code sets `owner_id` itself.

The component loads existing issues when it first appears. When you select **Seed sample data**, it creates one store and three related issues, then reloads the list to show them.

1. In `packages/frontend/src/`, create `IssueList.tsx`. The template's `lib/rayfin-client.ts` exports `getRayfinClient()`, which resolves the typed client.

    ```tsx
    import { useEffect, useState } from 'react';
    import { getRayfinClient } from './lib/rayfin-client';

    // Describe the selected fields, not the full Issue entity. The store is optional.
    type Row = { id: string; title: string; store?: { name: string } };

    async function seed() {
      // Get the configured client, typed for the app's registered entities.
      const client = await getRayfinClient();
      const session = client.auth.getSession();
      if (!session.isAuthenticated || !session.user) throw new Error('Sign in first.');

      const store = await client.data.Store.create({ name: 'Seattle flagship' });
      for (const title of ['Cracked frame weld', 'Loose brake lever', 'Paint chipped on fork']) {
        await client.data.Issue.create({
          title,
          severity: 'medium',
          unitsAffected: 1,
          reportedOn: new Date(),
          // Set ownership explicitly so the record passes the permission policy.
          owner_id: session.user.id,
          // Link this issue to the store created above.
          store: { id: store.id },
        });
      }
    }

    async function loadIssues(): Promise<Row[]> {
      const client = await getRayfinClient();
      // Request only these fields, including the related store's name.
      const rows = await client.data.Issue.select(['id', 'title', 'store.name']).execute();
      return rows as Row[];
    }

    export function IssueList() {
      const [rows, setRows] = useState<Row[]>([]);
      const refresh = async () => setRows(await loadIssues());
      // Load existing issues when the component mounts.
      useEffect(() => { void refresh(); }, []);
      return (
        <section>
          <button onClick={async () => { await seed(); await refresh(); }} className="bg-primary text-primary-foreground px-400 py-200 rounded-md">
            Seed sample data
          </button>
          <ul>
            {rows.map((r) => <li key={r.id}>{r.title} ({r.store?.name})</li>)}
          </ul>
        </section>
      );
    }
    ```

1. In `packages/frontend/src/App.tsx`, replace the `EmptyStatePreview` import with a named import for `IssueList`, and render `<IssueList />` in the `App` component. The braces in the import match the `export function IssueList()` declaration in the previous step.

    ```tsx
    import { IssueList } from './IssueList';

    function App() {
      return <IssueList />;
    }

    export default App;
    ```

    Leave the template's sign-in gate and authentication setup unchanged.

1. Start the development loop, sign in, and select **Seed sample data**.

    ```bash
    npm run dev
    ```

    You see three issues, each with the store name. Select the button once, because each selection adds another store and three more issues. That visible result confirms that the relationship, the owner-scoped policy, and the registration work together.

1. Stop the development loop with **Ctrl+C**.

> **Tip**: If you prefer, give a coding agent such as GitHub Copilot this task: add a component that seeds one store and three issues, and lists issues with their store name by using `client.data.Issue.select(['id', 'title', 'store.name']).execute()`. Review the result against the code in this exercise.

## Add an optional field

Requirements change. Adding an optional field is a low-risk schema change, because existing records get no value for the new column.

1. In `Issue.ts`, add a part number field that is optional and bounded.

    ```typescript
    @text({ max: 50, optional: true }) partNumber?: string;
    ```

1. In `packages/shared/src/index.ts`, add `partNumber?: string;` to `IssueRecord` so the client type matches the entity.
1. Apply the change.

    ```bash
    npx rayfin up
    ```

1. Confirm that the deployment is healthy.

    ```bash
    npx rayfin up status
    ```

1. Run `npm run dev`, sign in, and confirm that the three issues you seeded still appear.

The new column exists, and the existing records have no value for it. Nothing was lost.

## Attempt a rename

The store staff ask for a clearer name for the `unitsAffected` field. You try the rename and read what the CLI reports.

1. Stop the development loop with **Ctrl+C**. Restarting `npm run dev` applies the schema, so keep it stopped while you test a destructive change.
1. In `Issue.ts`, rename `unitsAffected` to `quantityAffected`. Change nothing else.
1. Apply only the database schema.

    ```bash
    npx rayfin up db apply
    ```

1. Read the CLI output. The command reports that the change could cause data loss and identifies the rename. Your output looks similar to this example. Paths and identifiers are replaced with placeholders.

    ```output
    🌐 DB Apply (Remote Mode)

    🎯 Target: Remote Rayfin item workload endpoint
    📍 Endpoint: https://api.fabric.microsoft.com/v1/workspaces/<workspace-id>/appBackends/<app-backend-id>
    🔧 Generating DAB configuration...
    👀 Found Rayfin project root: /path/to/issue-tracker

    > @rayfin-app/data@0.0.0 build
    > tsc -b

    ✅ Configuration generated: /path/to/issue-tracker/rayfin/.temp/dab-config.json

    🚀 Apply DAB configuration to server

    📄 Reading config from: /path/to/issue-tracker/rayfin/.temp/dab-config.json
    📡 Applying configuration to Rayfin server...
    ❌ Failed to apply configuration to remote endpoint
        DAB server responded with error: 400 Bad Request
        Details: Performing Rename column 'unitsAffected' to 'quantityAffected' in table 'Issues' migration would result in data loss but force mode is not enabled. Set 'force' to true in the request can allow the operation.
        RootActivityId: <activity-id>

    💡 Troubleshooting tips for remote apply:
        • Verify the Rayfin item workload is running and healthy
        • Check if 'rayfin up' completed successfully
        • Ensure your network can reach the remote endpoint
    ```

1. Don't run the command with `--force`. Instead, record in a sentence which column the CLI wants to drop and why that matters for the three issues.

## Restore the safe model

1. Rename the property back to `unitsAffected`, exactly as it was.

    ```typescript
    @int({ min: 1, default: 1 }) unitsAffected!: number;
    ```

1. Apply the schema again and confirm that the CLI no longer reports a destructive operation.

    ```bash
    npx rayfin up db apply
    npx rayfin up status
    ```

Adding an optional field preserves existing records. Renaming a field can cause data loss, so the CLI blocks the change unless you approve it with `--force`. Review the affected data and confirm that any loss is acceptable before you approve a destructive change.

## Challenge (optional)

If you have about five more minutes, apply what you practiced without step-by-step instructions. Adventure Works wants to record which staff member handles the follow-up for each issue.

1. Add a bounded, optional text field named `followUpBy` to the `Issue` entity. Choose a `max` length that fits a person's name.
1. Before you apply it, predict what happens to the three existing records.
1. Apply the change and confirm that the deployment is healthy.
1. Verify in the app that the existing issues still appear. Then change the seed code so a new issue includes a `followUpBy` value, and confirm that the value is stored.

If you need a hint, the pattern is the same as the `partNumber` field. Use `@text` with `max` and `optional: true`, add `?` to the property, and keep the record type in `packages/shared/src/index.ts` in step.

## Summary

In this exercise, you scaffolded a Fabric app, defined `Issue` and `Store` entities with bounded fields and explicit permissions, and related them with `@one()` and `@many()`. You registered the entities, applied the schema with `rayfin up`, and displayed seeded records in the app. You then added an optional field without losing data and stopped at the CLI's data-loss warning for a rename.

You have successfully completed this exercise.

## Clean up

If you've finished exploring, delete what you created in this exercise. A trial capacity allows only a limited number of SQL databases. Deleting the app also removes the test records and the exercise-only `Store` permission that it contains.

1. If the development loop is still running, stop it with **Ctrl+C**.
1. In the Fabric portal, open your workspace and delete the app item that `npx rayfin up` created.
1. Confirm in the workspace item list that no child items remain. If the app's SQL database remains, delete it too.
1. Delete the local `issue-tracker` project folder.
1. If you created a workspace only for this exercise, delete it.
