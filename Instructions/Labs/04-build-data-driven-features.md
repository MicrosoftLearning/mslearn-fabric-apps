---
lab:
    title: 'Build data-driven features with the Fabric Apps SDK'
    description: 'Create an issue tracker app, query data with the typed client, page and summarize results, and upload, show, and delete file attachments.'
    level: 300
    duration: 31
    islab: true
    primarytopics:
        - Microsoft Fabric
        - Fabric Apps
---

# Build data-driven features with the Fabric Apps SDK

In this exercise, you build the issue-reporting tool for Adventure Works Cycles as a Fabric app. You create the app and its data model, and then use the typed Fabric Apps client to list issues, page through results, summarize issues by status, and manage photo attachments in a Storage folder.

The app runs locally against a backend that is hosted in your own Fabric workspace. This exercise is self-contained: you create everything you need, and you delete it at the end.

In this exercise, you will:

- Create an app with the Data service, define the `Store` and `Issue` entities, and deploy them
- Build an issue list with an explicit field selection, a filter, ordering, and a related store field
- Reproduce the silent 100-record truncation, fix it with cursor pagination, and add a grouped status summary
- Add Storage, and upload, show, and delete a file attachment under owner-scoped folder permissions

This exercise should take approximately **31** minutes to complete.

## Prerequisites

To complete this exercise, you need:

- A Microsoft Fabric workspace on a trial or paid capacity where you can create app items. Storage isn't available in Power BI Pro workspaces.
- [Node.js](https://nodejs.org/) and npm installed on your local machine, at the version that the Fabric Apps quickstart requires
- [Visual Studio Code](https://code.visualstudio.com/) installed on your local machine
- Working knowledge of TypeScript with `async` and `await`, and familiarity with React state and data fetching
- The tenant setting **Users can access data stored in OneLake with apps external to Fabric** turned on. The setting is on by default for the organization. If uploads are refused later in the exercise, ask a Fabric administrator to check it.

> **Note**: A trial capacity allows only a few SQL databases. This exercise creates one app, and the clean up section removes it.

## Create the issue tracker project

First, scaffold a Universal App project and enable the Data service. You reuse this project for the rest of the exercise.

1. Open a terminal in the folder where you want to create the project.
1. Scaffold the project, sign in, and add the data modeling capability pack. Replace `<workspace-name>` with the name of your Fabric workspace.

    ```bash
    npm create @microsoft/rayfin@latest -- issue-tracker --workspace <workspace-name>
    cd issue-tracker
    npx rayfin login
    npm run pack:add -- data-modeling
    ```

1. Open the `issue-tracker` folder in Visual Studio Code.

## Define the entities

Define the `Issue` and `Store` entities, including a `status` field for filtering issues, and then deploy them.

1. In `packages/data/src/`, create or update `Store.ts` and `Issue.ts` with the entity definitions in the following code.

    ```typescript
    // Store.ts
    import { entity, authenticated, uuid, text, many } from '@microsoft/rayfin-core';
    import { Issue } from './Issue.js';

    @entity()
    @authenticated('*', { policy: (claims, item) => claims.sub.eq(item.user_id) })
    export class Store {
      @uuid() id!: string;
      @text({ max: 100 }) name!: string;
      @many(() => Issue) issues?: Issue[];
      @text({ max: 128 }) user_id!: string;
    }

    // Issue.ts
    import { entity, authenticated, uuid, text, int, date, set, one } from '@microsoft/rayfin-core';
    import { Store } from './Store.js';

    @entity()
    @authenticated('*', { policy: (claims, item) => claims.sub.eq(item.user_id) })
    export class Issue {
      @uuid() id!: string;
      @text({ max: 200 }) title!: string;
      @set('low', 'medium', 'high') severity!: 'low' | 'medium' | 'high';
      @set({ default: 'open' }, 'open', 'in-review', 'closed') status!: 'open' | 'in-review' | 'closed';
      @int({ min: 1, default: 1 }) unitsAffected!: number;
      @date() reportedOn!: Date;
      @uuid({ optional: true }) store_id?: string;
      @one(() => Store, { optional: true }) store?: Store;
      @text({ max: 128 }) user_id!: string;
    }
    ```

1. In `packages/data/src/index.ts`, import and export both entities, and add them to the `schema` array. Keep the template's existing `Item` registration and its `UniversalAppSchema` type export.

    ```typescript
    import { Item } from './Item.js';
    import { Issue } from './Issue.js';
    import { Store } from './Store.js';

    export type { UniversalAppSchema } from '@rayfin-app/shared';
    export { Item, Issue, Store };

    export const schema = [Item, Issue, Store];
    ```

1. In `packages/shared/src/index.ts`, keep the existing `ItemRecord` interface, add the following record interfaces, and update `UniversalAppSchema` as shown. These browser-safe types describe the data available to the frontend without importing the decorated entity classes.

    ```typescript
    export interface StoreRecord {
      id: string;
      name: string;
      issues?: IssueRecord[];
      user_id: string;
    }

    export interface IssueRecord {
      id: string;
      title: string;
      severity: 'low' | 'medium' | 'high';
      status: 'open' | 'in-review' | 'closed';
      unitsAffected: number;
      reportedOn: Date;
      store_id?: string;
      store?: StoreRecord;
      user_id: string;
    }

    export type UniversalAppSchema = {
      Item: ItemRecord;
      Issue: IssueRecord;
      Store: StoreRecord;
    };
    ```

1. Deploy the app and verify the deployment. The first deployment creates the app item and its SQL database, so it takes a few minutes.

    ```bash
    npx rayfin up
    npx rayfin up status
    ```

## Build the issue list

Now build a list screen that uses a typed query with an explicit field selection, a filter, and ordering.

1. Create `packages/frontend/src/IssueList.tsx` and paste the following complete file. It uses the template's `getRayfinClient()` function to load open issues, newest first, with the store name. Leave `packages/frontend/src/lib/rayfin-client.ts` unchanged.

    ```tsx
    import { useEffect, useState } from 'react';
    import { getRayfinClient } from './lib/rayfin-client';

    async function loadOpenIssues() {
      const client = await getRayfinClient();
      return client.data.Issue
        .select(['id', 'title', 'status', 'reportedOn', 'store.name'])
        .where({ status: { eq: 'open' } })
        .orderBy({ reportedOn: 'desc' })
        .execute();
    }

    type Row = Awaited<ReturnType<typeof loadOpenIssues>>[number];

    export function IssueList() {
      const [rows, setRows] = useState<Row[]>([]);
      useEffect(() => {
        loadOpenIssues().then(setRows);
      }, []);
      return (
        <ul>
          {rows.map((issue) => (
            <li key={issue.id}>
              {issue.title} ({issue.store?.name ?? 'No store'}) - {new Date(issue.reportedOn).toLocaleDateString()}
            </li>
          ))}
        </ul>
      );
    }
    ```

1. Open `packages/frontend/src/App.tsx`. Replace the `EmptyStatePreview` import and the `App` component with the following code. Keep any file header and the default export. Leave the template's authentication setup in `main.tsx` and `Root.tsx` unchanged.

    ```tsx
    import { IssueList } from './IssueList';

    function App() {
      return <IssueList />;
    }

    export default App;
    ```

1. In `IssueList.tsx`, insert the following `seedIssues` function immediately before `export function IssueList()`, outside the component. Policies check ownership but don't fill in the owner, so this function sets `user_id` for each sample record.

    ```typescript
    async function seedIssues() {
      const client = await getRayfinClient();
      const session = client.auth.getSession();
      if (!session.isAuthenticated || !session.user) throw new Error('Sign in first.');
      const store = await client.data.Store.create({
        name: 'Seattle flagship',
        user_id: session.user.id,
      });
      const titles = ['Cracked frame weld', 'Loose brake lever', 'Paint chipped on fork'];
      for (const [index, title] of titles.entries()) {
        await client.data.Issue.create({
          title,
          severity: (['high', 'medium', 'low'] as const)[index],
          status: index === 2 ? 'closed' : 'open',
          unitsAffected: 1 + index,
          reportedOn: new Date(Date.now() - index * 60_000),
          user_id: session.user.id,
          store: { id: store.id },
        });
      }
    }
    ```

1. Inside the `IssueList` component, insert this handler after the `useEffect` block and before `return`. It creates the sample records and reloads the list.

    ```typescript
    async function handleSeedIssues() {
      await seedIssues();
      setRows(await loadOpenIssues());
    }
    ```

1. Replace only the component's `return` block with the following code to add the **Seed 3 issues** button above the list. Keep the state, effect, and handler inside the component unchanged.

    ```tsx
    return (
      <div>
        <button type="button" onClick={handleSeedIssues} className="bg-primary text-primary-foreground px-400 py-200 rounded-md">
          Seed 3 issues
        </button>
        <ul>
          {rows.map((issue) => (
            <li key={issue.id}>
              {issue.title} ({issue.store?.name ?? 'No store'}) - {new Date(issue.reportedOn).toLocaleDateString()}
            </li>
          ))}
        </ul>
      </div>
    );
    ```

1. From the project root, run `npm run dev`, open the app, and sign in. Select **Seed 3 issues** once. The list refreshes after the sample records are created.

### Verify the result

Check that the typed query returns exactly the fields you select.

1. Confirm that the list shows only the two open issues, newest first, each with the store name **Seattle flagship**. The closed issue doesn't appear.
1. Temporarily remove `'title'` from the `select` array. The TypeScript compiler flags the `issue.title` read, and the list shows no titles, because the result contains only the fields you select.
1. Restore `'title'`.

The date column calls `new Date(...)` because returned dates are typed `Date | string`, so you convert them explicitly. The query filters on `status` in `where` so that the server returns only the rows you need. Filtering doesn't replace permissions, which the server enforces separately.

## Reproduce the truncation

Next, create more issues than a single page can hold and see how `execute()` behaves.

1. Add the following temporary seed function to `IssueList.tsx`, outside the component. It creates 105 issues in batches of 15 so the requests finish quickly.

    ```typescript
    async function seedMany() {
      const client = await getRayfinClient();
      const me = client.auth.getSession().user?.id;
      if (!me) throw new Error('Sign in first.');
      const statuses = ['open', 'in-review', 'closed'] as const;
      const severities = ['low', 'medium', 'high'] as const;
      for (let batch = 0; batch < 7; batch++) {
        await Promise.all(
          Array.from({ length: 15 }, (_, i) => {
            const n = batch * 15 + i + 1;
            return client.data.Issue.create({
              title: `Seed issue ${n}`,
              status: statuses[n % 3],
              severity: severities[n % 3],
              unitsAffected: 1 + (n % 4),
              reportedOn: new Date(Date.now() - n * 60_000),
              user_id: me,
            });
          }),
        );
      }
    }
    ```

1. In the component's `return` block, add a **Seed 105 issues** button next to the existing seed button. Select it once, and wait for it to finish. Together with the three issues from the first seed, the app now has 108 issues.

    ```tsx
    <button type="button" onClick={() => seedMany()} className="bg-primary text-primary-foreground px-400 py-200 rounded-md">
      Seed 105 issues
    </button>
    ```

1. Change your list query to remove the `.where({ status: { eq: 'open' } })` line, so that it matches all issues, and keep `execute()`. Reload the app so that the list loads again.
1. Count the list items. Confirm that the list stops at 100 even though 108 issues exist. No error appears.

    `execute()` returns a single page, with 100 records by default, without pagination metadata. Think about what you would see if the list had 99 or 100 matching issues. The result gives no signal about whether more rows exist.

## Fix it with pagination

Replace the single-page query with forward cursor pagination so that every issue is reachable.

1. Replace the `loadOpenIssues` function and the `Row` type immediately below it with the following code. The existing `.execute()` call is inside this function. The replacement returns a page and accepts an optional cursor. Keep the imports, `seedIssues`, and `seedMany` unchanged.

    ```tsx
    async function loadOpenIssues(cursor?: string) {
      const client = await getRayfinClient();
      const query = client.data.Issue
        .select(['id', 'title', 'status', 'reportedOn', 'store.name'])
        .orderBy({ reportedOn: 'desc' })
        .orderBy({ id: 'asc' })
        .first(25);

      return (cursor ? query.after(cursor) : query).executePaginated();
    }

    type Row = Awaited<ReturnType<typeof loadOpenIssues>>['items'][number];
    ```

1. Inside `IssueList`, replace the existing state, `useEffect`, and the `handleSeedIssues` handler with the following code, stopping before the `return` block. The first page loads when the component appears. Each seed handler refreshes the first page and resets the cursor, while `loadMore` appends the next page. Keep the existing `return` block for now.

    ```tsx
    const [rows, setRows] = useState<Row[]>([]);
    const [cursor, setCursor] = useState<string | undefined>();
    const [more, setMore] = useState(true);
    const [loading, setLoading] = useState(false);
    const [error, setError] = useState<string | null>(null);

    useEffect(() => {
      refreshIssues();
    }, []);

    async function refreshIssues(seed?: () => Promise<void>) {
      setLoading(true);
      setError(null);
      try {
        if (seed) await seed();
        const page = await loadOpenIssues();
        setRows(page.items);
        setCursor(page.endCursor ?? undefined);
        setMore(page.hasNextPage);
      } catch (error) {
        setError(error instanceof Error ? error.message : 'Unable to load issues.');
      } finally {
        setLoading(false);
      }
    }

    async function handleSeedIssues() {
      if (loading) return;
      await refreshIssues(seedIssues);
    }

    async function handleSeedManyIssues() {
      if (loading) return;
      await refreshIssues(seedMany);
    }

    async function loadMore() {
      if (loading || !more) return;
      setLoading(true);
      setError(null);
      try {
        const page = await loadOpenIssues(cursor);
        setRows((previousRows) => [...previousRows, ...page.items]);
        setCursor(page.endCursor ?? undefined);
        setMore(page.hasNextPage);
      } catch (error) {
        setError(error instanceof Error ? error.message : 'Unable to load issues.');
      } finally {
        setLoading(false);
      }
    }
    ```

1. In the existing `return` block, change the **Seed 105 issues** button to call `handleSeedManyIssues`, and add `disabled={loading}` to both seed buttons. Then insert the following code after `</ul>` and before the closing `</div>`. Keep both seed buttons and the list markup, including the store name and date.

    ```tsx
    {error && <p role="alert">{error}</p>}
    <button
      type="button"
      onClick={loadMore}
      disabled={loading || !more}
      className="bg-primary text-primary-foreground px-400 py-200 rounded-md disabled:opacity-60"
    >
      {loading ? 'Loading...' : 'Load more'}
    </button>
    ```

1. Open the app. The first 25 issues load automatically. Select **Load more** until the button stays disabled. Confirm that all 108 issues are reachable, in five pages of 25 or fewer.

## Add a status summary

Add a summary that the server computes across all rows.

1. Add a summary that groups by status, counts issues, and sums `unitsAffected`. Run the aggregation as its own query, and don't combine it with `select` or `orderBy`. `unitsAffected` is a required numeric field, so `count` on it returns the number of issues in each group.

    ```typescript
    const summary = await client.data.Issue
      .groupBy(['status'])
      .aggregate({
        issues: { count: 'unitsAffected' },
        affected: { sum: 'unitsAffected' },
      })
      .execute();
    ```

1. Display each status with its counted and summed values. Sort the rows in TypeScript if you want a fixed order.
1. Verify that the `issues` counts add up to the number of rows you reached with **Load more**. The summary is correct even though an unpaged list isn't, because the server computes it across all rows.

## Add Storage

Storage lets an app upload, download, list, and delete files through the same client and signed-in session as data. Files live in OneLake behind the app's backend. Folder permissions control access to files, just as entity permissions control access to records. There is no local Storage emulator: the frontend on `localhost` reads and writes remote files.

1. Stop the dev server, and then add the Storage capability pack in the project root.

    ```bash
    npm run pack:add -- storage
    ```

    The pack enables Storage and the Data service, adds a starter `Attachment` folder with owner-scoped access, and registers Storage on the typed client.

1. Open `packages/storage/` and find the `Attachment` class. Confirm that it extends `StorageObject` and has a `@blob()` decorator and an authenticated role rule. The starter declaration uses this pattern:

    ```typescript
    import { blob, mb, role, StorageObject } from '@microsoft/rayfin-core';

    @blob({ maxSize: mb(10) })
    @role('authenticated', '*', {
      policy: (claims, item) => claims.sub.eq(item.owner_id),
    })
    export class Attachment extends StorageObject {}
    ```

    `owner_id` is the uploader's `sub` claim, so this rule limits each signed-in user to their own files. Every folder needs at least one authenticated rule. Anonymous Storage permissions aren't supported.

1. Open the client module, `packages/frontend/src/lib/rayfin-client.ts`, and confirm that `storageService` is registered.
1. Deploy and apply the folder. Don't interrupt the command. If the output reports a storage warning, run `npx rayfin up storage apply` to retry only the folder step.

    ```bash
    npx rayfin up
    npx rayfin up status
    ```

> [!WARNING]
> Removing a folder declaration and applying the change permanently deletes every object in that folder. Apply refuses to remove a non-empty folder unless you pass `--force`. Don't use `--force` to clean up one file, and don't interrupt an upload or deletion to test error handling. Interrupted operations can block a path for about 70 minutes.

## Upload, show, and delete a photo

Add a component that uploads a photo to the `Attachment` folder, shows it, and deletes it. Folder permissions govern each operation, so each signed-in user sees only their own files.

1. Create `packages/frontend/src/Attachments.tsx` with the following code. The component uses the template's `getRayfinClient()` function, lets you pick an image, and uploads it to the `Attachment` folder.

    ```tsx
    import { useEffect, useState } from 'react';
    import { isStorageError } from '@microsoft/rayfin-storage';
    import { getRayfinClient } from './lib/rayfin-client';

    export function Attachments() {
      const [items, setItems] = useState<{ path: string; size: number }[]>([]);
      const [message, setMessage] = useState('');
      const [preview, setPreview] = useState<{ path: string; url: string } | null>(null);

      useEffect(() => {
        return () => {
          if (preview) URL.revokeObjectURL(preview.url);
        };
      }, [preview]);

      async function refresh() {
        const client = await getRayfinClient();
        setItems((await client.storage.Attachment.list({ limit: 20 })).items);
      }

      async function upload(file: File) {
        try {
          const client = await getRayfinClient();
          await client.storage.Attachment.upload(file.name, file);
          setMessage('Uploaded.');
          await refresh();
        } catch (error) {
          setMessage(isStorageError(error) ? `${error.code}: ${error.message}` : 'Upload failed.');
        }
      }

      async function previewFile(path: string) {
        try {
          const client = await getRayfinClient();
          const result = await client.storage.Attachment.download(path);
          const blob = await new Response(result.stream, {
            headers: result.contentType ? { 'Content-Type': result.contentType } : undefined,
          }).blob();
          setPreview({ path, url: URL.createObjectURL(blob) });
          setMessage('Photo downloaded.');
        } catch (error) {
          setMessage(isStorageError(error) ? `${error.code}: ${error.message}` : 'Download failed.');
        }
      }

      async function remove(path: string) {
        try {
          const client = await getRayfinClient();
          await client.storage.Attachment.delete(path);
          if (preview?.path === path) setPreview(null);
          setMessage('Deleted.');
          await refresh();
        } catch (error) {
          setMessage(isStorageError(error) ? `${error.code}: ${error.message}` : 'Delete failed.');
        }
      }

      return (
        <section>
          <input type="file" accept="image/*" onChange={(e) => e.target.files?.[0] && upload(e.target.files[0])} />
          <p>{message}</p>
          <ul>
            {items.map((item) => (
              <li key={item.path}>
                {item.path} ({item.size} bytes)
                <button
                  type="button"
                  onClick={() => previewFile(item.path)}
                  className="bg-primary text-primary-foreground px-400 py-200 rounded-md"
                >
                  Preview
                </button>
                <button
                  type="button"
                  onClick={() => remove(item.path)}
                  className="bg-primary text-primary-foreground px-400 py-200 rounded-md"
                >
                  Delete
                </button>
              </li>
            ))}
          </ul>
          {preview && (
            <img
              src={preview.url}
              alt={`Photo attachment at ${preview.path}.`}
              className="max-w-full h-auto"
            />
          )}
        </section>
      );
    }
    ```

    `upload` builds its returned `object` from the request. Calling `list` after the upload retrieves server-assigned metadata. Storage operations throw a `StorageError` with a code such as `Conflict`, `TooLarge`, `UnsupportedContentType`, or `PermissionDenied`. The component uses `isStorageError` to display that code and message. The client doesn't retry automatically. The effect releases the previous object URL when the preview changes or the component unmounts.

1. In `packages/frontend/src/App.tsx`, add `import { Attachments } from './Attachments';` alongside the existing imports. Replace the `App` component with the following code, keeping the default export.

    ```tsx
    function App() {
      return (
        <>
          <IssueList />
          <Attachments />
        </>
      );
    }
    ```

1. Restart `npm run dev`. Storage is remote-only, so the app on `localhost` reads and writes the same remote folder as the deployed app.

    > **Tip**: During development, `npx rayfin dev storage apply` applies folder changes without restarting the session.

1. Open the app, sign in, and upload a small image. Confirm that the file appears in the list.
1. Upload the same file name again and confirm that you see a `Conflict` message, because the folder doesn't overwrite by default.
1. Select **Preview** for the uploaded file and confirm that the photo appears below the list.
1. Select **Delete** for the file and confirm that the list and preview are empty.

> [!IMPORTANT]
> Don't remove the folder declaration to delete one file. Removing a declaration deletes every object in the folder.

## Summary

In this exercise, you created a Fabric app with the Data service and built an issue list with a typed query. You reproduced the silent 100-record truncation, fixed it with cursor pagination, and added a status summary that the server computes. You also added Storage and uploaded, showed, and deleted a photo under owner-scoped folder permissions.

You have successfully completed this exercise.

## Clean up

If you've finished exploring, delete the resources that you created in this exercise. The exercise doesn't loosen any permissions, and it doesn't change tenant settings. Entity and folder policies are owner-scoped, and the app item holds all the test data.

1. In the running app, delete any test files that remain in the `Attachment` folder by using **Delete**. Don't remove the folder declaration to clean up.
1. Stop the dev server by pressing **Ctrl+C** in the terminal.
1. In the Fabric portal, open your workspace, and delete the `issue-tracker` app item. Delete removes the app's test issues and stores along with it.
1. Check whether any child items of the app remain in the workspace, and delete them. A trial capacity allows only a limited number of SQL databases.
1. Delete the local project folder. From the folder that contains the project, run the command for your shell:

    ```bash
    rm -rf issue-tracker
    ```

    ```powershell
    Remove-Item -Recurse -Force issue-tracker
    ```
