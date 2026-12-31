---
lab:
    title: 'Secure an app with Fabric SSO and data permissions'
    description: 'Add Fabric single sign-on to a Fabric app, enforce owner-only data permissions on the server, and verify that denied requests stay denied.'
    level: 300
    duration: 27
    islab: true
    primarytopics:
        - Microsoft Fabric
        - Fabric Apps
---

# Secure an app with Fabric SSO and data permissions

An app that shows the right data in its interface isn't necessarily secure, because anyone can call the data API without using your screens. In a Fabric app, you secure data by choosing how users sign in and by writing permissions on the data model, where the server enforces them on every request.

In this exercise, you scaffold a Fabric app for Adventure Works Cycles by using the Rayfin CLI, add Fabric single sign-on (SSO) sign-in and sign-out controls, and write owner-only permissions for a lab entity. You then test the permissions as a single signed-in user and confirm that the server denies requests that have no session.

In this exercise, you will:

- Scaffold a Fabric app, enable its data service, and confirm that sign-in works
- Add sign-in and sign-out controls that surface errors, and scope allowed redirect origins
- Write owner-only permissions for a lab entity and test them against a record that belongs to another user
- Inspect hosting and anonymous access controls, and verify that a request without a session is denied

This exercise should take approximately **27** minutes to complete.

> **Note**: Some of the technologies used in this exercise are in preview or in active development. You may experience some unexpected behavior, warnings, or errors.

## Prerequisites

To complete this exercise, you need:

- A Microsoft Fabric tenant where a Fabric administrator enabled the **Fabric Apps** tenant setting for you. If you can't create Fabric Apps items, ask an administrator.
- A Fabric workspace where you have the Contributor, Member, or Admin role, assigned to a Fabric trial or paid capacity. If you don't have a capacity, see [Fabric trial capacity](https://learn.microsoft.com/fabric/fundamentals/fabric-trial). A trial capacity allows only a few SQL databases, so use a workspace with room for one more.
- A capacity in a region that supports Fabric Apps. Check [Fabric region availability](https://learn.microsoft.com/fabric/admin/region-availability), because Fabric Apps isn't available in every region yet.
- [Node.js](https://nodejs.org/) 24 installed. The CLI supports Node.js 20, 22, and 24, and the default project template needs 22.13 or later.
- A code editor, such as [Visual Studio Code](https://code.visualstudio.com/), and a web browser that allows pop-up windows from the sign-in page.

> **Note**: This exercise doesn't require anonymous data access to be enabled in your tenant. Don't ask your administrator to enable it.

## Create the app project

You start by creating a Universal App project that runs locally and has the data service enabled. The exercise uses this project for all the remaining sections.

1. In a terminal, run `node --version`. The output starts with `v24` if you use the recommended version.
1. Go to the folder where you keep projects.
1. Run the scaffold command. Replace *{workspace-name}* with the name of your workspace.

    ```bash
    npm create @microsoft/rayfin@latest -- secure-app --workspace {workspace-name}
    ```

1. At **How would you like to start?**, select **Use default template** and press Enter. This creates a Universal App. Answer any prompts that remain. The **Project created successfully!** message confirms that scaffolding completed.
1. Go to the new folder and install dependencies.

    ```bash
    cd secure-app
    npm install
    ```

    This installs the project's dependencies, including the Rayfin CLI and SDK packages used by the template. You don't need to install the CLI globally.

1. Sign in to Fabric. A browser window opens for Microsoft Entra sign-in.

    ```bash
    npx rayfin login
    ```

1. Enable the data service by running the `data-modeling` capability pack from the project root.

    ```bash
    npm run pack:add -- data-modeling
    ```

    The command turns on the data service in `rayfin/rayfin.yml`, adds a starter `Item` entity with owner-scoped access, and registers it.

1. Open the project folder in your editor.

The Universal App template already includes Fabric auth wiring and a configured client in `packages/frontend`, so you adapt existing code instead of starting from nothing. In Rayfin 2.0, the client comes from `RayfinClient.create()` with `browserSession()` as its `auth` adapter. A client without `browserSession()` has no `client.auth` and can't use Fabric SSO.

## Review the sign-in configuration

Before you change any code, check the auth settings in the project and confirm that sign-in works.

1. Open `rayfin/rayfin.yml`. Find `services.auth`.
1. Confirm that `enabled` and `fabric.enabled` are `true`, and that `allowedRedirectUris` contains `http://localhost:5173`. Remove any origin that you don't control.
1. In the terminal, run `npm run dev`. Keep this terminal open, and use a second terminal for the other commands in this exercise. If you edit `rayfin/rayfin.yml` later, restart the session, because auth settings changes need a backend restart or a redeploy.
1. Open the local app at the URL printed by `npm run dev`. Select the sign-in button, and complete the Fabric sign-in in the window that opens. Confirm that the sign-in succeeds and that the app content appears.

## Add sign-in and sign-out controls

The template's auth service, auth context, and sign-in gate already handle sign-in. In this section, you add a panel that shows the signed-in user, adds sign-out, and displays errors.

1. Open `packages/frontend/src/lib/rayfin-client.ts` and locate `RayfinClient.create()`.
1. Open `packages/frontend/src/services/rayfin-auth.service.ts` and locate the call to `ensureSignedInWithFabric()` in its `signIn()` method.
1. Review `packages/frontend/src/hooks/auth.context.ts` to see the session state and sign-in controls exposed by `useAuth()`.
1. Create `packages/frontend/src/SessionPanel.tsx` and add the following code. Reuse the existing auth context and shared client rather than creating a separate client or duplicating the Fabric sign-in configuration.

    ```tsx
    import { useState } from 'react';

    import { useAuth } from './hooks/auth.context';
    import { getRayfinClient } from './lib/rayfin-client';

    export function SessionPanel() {
      const { session, isAuthenticated, signIn, isSigningIn, signInError, canSignIn } = useAuth();
      const [error, setError] = useState('');
      const [isSigningOut, setIsSigningOut] = useState(false);

      async function signOut() {
        setError('');
        setIsSigningOut(true);
        try {
          const client = await getRayfinClient();
          await client.auth.signOut();
        } catch (error) {
          setError(error instanceof Error ? error.message : 'Sign-out failed.');
        } finally {
          setIsSigningOut(false);
        }
      }

      return (
        <div className="flex flex-wrap items-center gap-300 p-400">
          {isAuthenticated ? (
            <>
              <span>{session?.user?.email ? `Signed in as ${session.user.email}` : 'Signed in'}</span>
              <button onClick={signOut} disabled={isSigningOut}>
                {isSigningOut ? 'Signing out...' : 'Sign out'}
              </button>
            </>
          ) : (
            <button onClick={signIn} disabled={!canSignIn || isSigningIn}>
              {isSigningIn ? 'Signing in...' : 'Sign in with Fabric'}
            </button>
          )}
          {(error || signInError) && <p role="alert">{error || signInError?.message}</p>}
        </div>
      );
    }
    ```

    The existing auth service resolves the Fabric sign-in configuration. `useAuth()` provides the current session, sign-in state, and sign-in errors, so the panel doesn't need its own `fabricOptions` object or session subscription. The sign-out handler awaits `getRayfinClient()` to use the same configured client as the rest of the app. It disables the button while sign-out is in progress and displays any failure in an alert.

1. Open `packages/frontend/src/App.tsx` and add the following import alongside the existing imports:

    ```tsx
    import { SessionPanel } from './SessionPanel';
    ```

1. In the JSX returned by `App`, add `<SessionPanel />` before the existing `<EmptyStatePreview />`, and wrap both elements in a fragment. Keep the existing auth provider and `AuthGate` in `Root.tsx` in place. When the gate hides the app after sign-out, its sign-in screen handles the next sign-in.

    ```tsx
    function App() {
      return (
        <>
          <SessionPanel />
          <EmptyStatePreview />
        </>
      );
    }
    ```

1. Save your changes. After authentication completes, confirm that the header shows your email and **Sign out**. If the session doesn't include an email, the panel shows **Signed in** instead.

## Verify both sign-in states

Test the signed-out state and a canceled sign-in, and confirm that errors are visible instead of silent.

1. In the app, select **Sign out** and confirm that the existing auth gate hides the protected content and shows its sign-in screen.
1. Select the sign-in button, and close the sign-in window before you finish. Confirm that the sign-in screen shows an error message instead of nothing. The message comes from the `FABRIC_AUTH_POPUP_CLOSED` error.

    ![Screenshot of the Fabric app sign-in screen showing an error that sign-in was canceled because the sign-in window was closed.](../media/03-sign-in-canceled.png)

1. Select the sign-in button again and complete sign-in. Confirm that your email appears with a **Sign out** button.

The sign-in call runs from the click handler because the popup flow can be blocked when it runs on page load or after an unrelated `await`. The auth provider catches sign-in failures and exposes them through `signInError`. The panel displays that message when it's rendered, while the existing auth gate handles the signed-out screen. Sign-out failures appear through the panel's own error state.

The redirect list matters for a different reason. Each origin in `allowedRedirectUris` can receive a Fabric SSO handoff for your app, so an origin you don't own, or a wildcard, lets another site start a sign-in against your backend. When you deploy later in this exercise, `rayfin up` adds the deployed origin to this list. Review the list again then.

## Define an owner-only lab entity

Now you write permissions on the data model, where the server enforces them. A lab-only create rule lets you create a record owned by a made-up user, so you can test owner-only access with a single account.

> **Warning**: The create rule in this exercise deliberately doesn't restrict `user_id`, so one account can create a record with another owner. Use it only in this exercise. The clean up section removes the lab-only entity.

1. In `packages/data/src/`, create `LabIssueReport.ts` and add the following code.

    ```typescript
    import {
      entity,
      authenticated,
      uuid,
      text,
    } from '@microsoft/rayfin-core';

    @entity()
    @authenticated('create') // lab only: no policy, so any owner id can be set on create
    @authenticated('read', {
      policy: (claims, item) => claims.sub.eq(item.user_id),
      exclude: ['internalNote'],
    })
    @authenticated(['update', 'delete'], {
      policy: (claims, item) => claims.sub.eq(item.user_id),
    })
    export class LabIssueReport {
      @uuid() id!: string;
      @text({ max: 200 }) title!: string;
      @text({ max: 500, optional: true }) internalNote?: string;
      @text({ max: 128 }) user_id!: string;
    }
    ```

    The create rule has no policy, the read rule hides `internalNote` and limits rows to the owner, and the update and delete rules limit rows to the owner.

1. In `packages/data/src/index.ts`, import `LabIssueReport` with a `.js` extension and add it to the `schema` array. Keep the existing lines.

    ```typescript
    import { LabIssueReport } from './LabIssueReport.js';

    export const schema = [Item, LabIssueReport];
    ```

1. In `packages/shared/src/index.ts`, add a record type for `LabIssueReport` and add it to `UniversalAppSchema`. The frontend imports this file, so it doesn't import the decorated classes.

    ```typescript
    export interface LabIssueReportRecord {
      id: string;
      title: string;
      internalNote?: string;
      user_id: string;
    }

    export type UniversalAppSchema = {
      Item: ItemRecord;
      LabIssueReport: LabIssueReportRecord;
    };
    ```

1. In the second terminal, apply the schema and confirm that the deployment is healthy. The first `rayfin up` also publishes the static app and adds the deployed origin to `allowedRedirectUris`, so review that list afterward.

    ```bash
    npx rayfin up
    npx rayfin up status
    ```

## Test as the owner

Next, you create one record owned by you and one owned by a made-up user, and then try to read and change them.

1. Create `packages/frontend/src/PermissionLab.tsx` and add the following code. The `attempt` helper logs each call's outcome, so a rejection and a result look different.

    ```tsx
    import { useState } from 'react';
    import { getRayfinClient } from './lib/rayfin-client';

    export function PermissionLab() {
      const [log, setLog] = useState<string[]>([]);
      const add = (line: string) => {
        console.log(line);
        setLog((l) => [...l, line]);
      };

      async function attempt(label: string, call: () => Promise<unknown>) {
        try {
          add(`${label}: returned ${JSON.stringify(await call())}`);
        } catch (e) {
          add(`${label}: rejected (${e instanceof Error ? e.message : 'error'})`);
        }
      }

      async function run() {
        const client = await getRayfinClient();
        const me = client.auth.getSession().user?.id;
        if (!me) return add('Sign in first.');
        const mineId = crypto.randomUUID();
        const otherId = crypto.randomUUID();
        const lab = client.data.LabIssueReport;

        await attempt('Create mine', () =>
          lab.create({ id: mineId, title: 'Mine', internalNote: 'Private note', user_id: me }));
        await attempt('Create not mine', () =>
          lab.create({ id: otherId, title: 'Not mine', user_id: 'someone-else' }));
        await attempt('Read titles', () => lab.select(['id', 'title']).execute());
        await attempt('Read excluded field', () => lab.select(['id', 'internalNote']).execute());
        await attempt('Update mine', () => lab.update({ id: mineId }, { title: 'Mine, edited' }));
        await attempt('Update not mine', () => lab.update({ id: otherId }, { title: 'Changed' }));
        await attempt('Delete not mine', () => lab.delete({ id: otherId }));
      }

      return (
        <section>
          <button onClick={run}>Run permission check</button>
          <ul>{log.map((l, i) => <li key={i}>{l}</li>)}</ul>
        </section>
      );
    }
    ```

    The code supplies its own `id` values, so the update and delete calls don't depend on reading back a record that you can't read. The `user_id: 'someone-else'` value stands in for another user, because you have only one account.

1. In `packages/frontend/src/App.tsx`, import `PermissionLab` and render it after `<EmptyStatePreview />`.

    ```tsx
    import { PermissionLab } from './PermissionLab';

    function App() {
      return (
        <>
          <SessionPanel />
          <EmptyStatePreview />
          <PermissionLab />
        </>
      );
    }
    ```

1. Save your changes, and restart `npm run dev` if it isn't running. Open the app, sign in, and select **Run permission check**.

## Read the permission results

Work through the log from top to bottom.

1. **Create mine** and **Create not mine** are accepted. The lab-only create rule has no policy, so it accepts any `user_id`.
1. **Read titles** lists **Mine** but not **Not mine**. The read policy compares `claims.sub` to `user_id`, so the server hides the record that another user owns.
1. **Read excluded field** doesn't return the `internalNote` value. Note whether the server rejects the request or leaves the field out.
1. **Update mine** succeeds, and the result shows the new title. This confirms that the update policy lets you change your own record.
1. **Update not mine** and **Delete not mine** don't change the other record. A refused call appears as `rejected` in the log. If your project reports no error instead, the call matched no row that you're allowed to change. Either way, the decision came from the server and not from your code.
1. Open the browser developer tools **Network** tab and find the data requests. Your code sent every request, and the server alone decided each outcome.

The app can create a record owned by `someone-else` only because the lab-only create rule has no policy. The read rule is what keeps that record hidden, and the `exclude` option keeps `internalNote` out of every read, including your own record. A real app would never ship the unconstrained create rule, because it lets any signed-in user write rows that belong to someone else.

## Inspect hosting and anonymous access controls

Anonymous access and static hosting are governed by separate controls. In this section, you inspect them without enabling anonymous access.

1. Open `rayfin/rayfin.yml` and find `services.staticHosting.assetAccess`. Note whether it's `protected` or `public`. The Universal App template sets `protected`.
1. Search your data package (`packages/data/src/`) for `@anonymous` or `@role('anonymous')`. Confirm that no entity grants anonymous access. The `LabIssueReport` entity uses `@authenticated()` only, and the starter `Item` entity uses `@role('authenticated', ...)`, which is the same role.
1. Decide who can change the tenant control. The **Enable anonymous data access for Fabric Apps (Preview)** setting belongs to a Fabric tenant administrator, and it's off by default. Don't ask for it to be enabled for this exercise.

## Verify that unauthenticated requests are denied

Finally, you send the same query without a session and confirm that the server refuses it.

1. In `packages/frontend/src/PermissionLab.tsx`, add this function inside `PermissionLab`, next to `run`.

    ```tsx
    async function unauthenticatedCheck() {
      const client = await getRayfinClient();
      await client.auth.signOut();
      await attempt('Read without a session', () =>
        client.data.LabIssueReport.select(['id', 'title']).execute());
    }
    ```

1. Add a second button that calls it, next to the existing button.

    ```tsx
    <button onClick={unauthenticatedCheck}>Run signed-out check</button>
    ```

1. Save your changes. In the app, sign in if needed, and then select **Run signed-out check**. If the template's sign-in gate hides `PermissionLab` after sign-out, read the result in the browser console, because `attempt` also writes each line there.
1. Confirm that the call is rejected, or at minimum that it returns no rows. Open the **Network** tab, find the request, and note its status code and message.
1. Sign in again, select **Run permission check**, and confirm that your own record is visible again.

The call reached the data API through the same client, with no session. The server refused it, regardless of what your UI would have shown.

## Summary

In this exercise, you scaffolded a Fabric app and added Fabric SSO sign-in and sign-out controls that surface errors. You wrote owner-only permissions on a lab entity, tested them against a record owned by another user, and verified that the server denies a request that has no session.

You have successfully completed this exercise.

## Clean up

If you've finished exploring, remove the resources that you created in this exercise. The lab-only create rule is deliberately permissive, so don't reuse this app or its data for anything else.

1. In the terminal where `npm run dev` is running, press **Ctrl+C** to stop the local app.
1. Remove the `LabIssueReport` entity so the lab-only create rule and the test records don't remain in the deployed app. Delete `packages/data/src/LabIssueReport.ts`, remove `LabIssueReport` from the `schema` array in `packages/data/src/index.ts`, and remove `LabIssueReportRecord` and `LabIssueReport` from `packages/shared/src/index.ts`. Delete `packages/frontend/src/PermissionLab.tsx` and its references in `App.tsx`.
1. Apply the change from the project root. Review the operations that the CLI lists before you accept them.

    ```bash
    npx rayfin up db apply --force
    ```

1. Open your workspace in the Fabric portal. Delete the app item that `rayfin up` created and any remaining child items.
1. Delete the local project folder. Go to the folder that contains `secure-app`, and then run the command.

    ```bash
    cd ..
    rm -rf secure-app
    ```

    On Windows PowerShell, use `Remove-Item -Recurse -Force secure-app`.
