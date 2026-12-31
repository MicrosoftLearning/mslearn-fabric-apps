---
lab:
    title: 'Add secure server-side logic with Fabric Apps Functions'
    description: 'Scaffold a function in a Fabric app, keep a secret on the server, call the Fabric REST API as the app identity, deploy, and diagnose a function that fails only after deployment.'
    level: 300
    duration: 41
    islab: true
    primarytopics:
        - Microsoft Fabric
        - Fabric Apps
        - Rayfin
---

# Add secure server-side logic with Fabric Apps Functions

Adventure Works Cycles needs a shipment lookup tool that keeps a carrier API key off the client and lists the Fabric workspaces that the app can reach. In this lab, you create a new Fabric app and add server-side functions to it. A function runs next to the data, keeps secrets on the server, and calls other services as the app identity.

In this lab, you will:

- Create a Fabric app, add Functions, and confirm that Functions deploy in your workspace
- Register a function and run it locally
- Store a demonstration secret and read it in a function without exposing it to the browser
- Declare an audience and call the Fabric REST API from a function
- Deploy the app, compare local and deployed identities, and diagnose a failure that appears only after deployment

This lab is self-contained. It creates its own app, so you don't need an existing project, data model, or carrier account. A supplied carrier simulation stands in for a real carrier API.

This lab takes approximately **41** minutes to complete.

> **Note**: Some of the technologies used in this lab are in preview or in active development. You may experience some unexpected behavior, warnings, or errors.

## Prerequisites

To complete this lab, you need:

- [Node.js](https://nodejs.org/) 24 installed on your local machine
- [Visual Studio Code](https://code.visualstudio.com/) installed on your local machine
- [Azure Functions Core Tools](https://learn.microsoft.com/azure/azure-functions/functions-run-local) version 4 installed, or consent for the Rayfin CLI to install it when it prompts you
- A Microsoft Fabric workspace on a trial or paid capacity in which you can create app items, in a region and tenant where Functions are available

> **Note**: Functions aren't supported in Power BI Pro workspaces and aren't available in every region or tenant.

## Create the project and check Functions availability

You confirm that Functions work in your workspace before you design around them. A single deployment of a minimal app with Functions enabled provides that evidence, and it creates the remote app that secrets need later.

1. In a terminal, confirm that `node --version` reports Node.js 24.
1. Scaffold the app, replacing *{workspace-name}* with your development workspace's name. Accept the default Universal App template.

    ```bash
    npm create @microsoft/rayfin@latest -- adventure-functions --workspace <workspace-name>
    cd adventure-functions
    ```

1. Open the `adventure-functions` folder in Visual Studio Code. In its integrated terminal, sign in with the account that can create items in your workspace.

    ```bash
    npx rayfin login
    ```

1. In the project root, add Functions to the app.

    ```bash
    npm run pack:add -- functions
    ```

    The pack creates `packages/functions`, installs the matching SDKs, and wires the frontend service and root development commands.

    > **Important**: Don't use `rayfin functions init` for this Universal App. That command targets the legacy `rayfin/functions` location and can leave a second Functions project with different generated types.

1. Open `rayfin/rayfin.yml` and confirm that `services.functions.enabled` is `true` and `services.functions.auth.type` is `application`.
1. Deploy the app and check its status.

    ```bash
    npx rayfin up

    npx rayfin up status
    ```

1. Confirm that the deployment succeeds.

If deployment reports that Functions aren't available in the workspace's region or tenant, use a supported development workspace before you continue. A different deployment error can indicate a configuration or permission issue rather than service availability.

## Explore the Functions package

The Functions package holds the registration file and a generated types file that the frontend uses.

1. Open `packages/functions/` and find the registration file `src/function_app.ts` and the generated `src/types.ts`.
1. Confirm that handlers are registered with `udf.func(name, handler, [])` and that the context is the last parameter.
1. Don't edit `types.ts`. The tooling regenerates it.

## Register and run a function locally

You register a greeting function, wire the frontend client to it, and run the app locally.

### Register the greeting

This lab doesn't use entities or a data model, so `AppSchema` is empty. Later sections add handlers to this same file.

1. Replace the starter code in `packages/functions/src/function_app.ts` with the following complete registration file.

    ```typescript
    import {
        UserDataFunctions,
        type RayfinContext,
    } from '@microsoft/fabric-user-data-functions';

    export type AppSchema = Record<string, never>;
    const udf = new UserDataFunctions();

    udf.func(
        'greet',
        async (name: string, _ctx: RayfinContext<AppSchema>): Promise<string> => `Hello, ${name}.`,
        [],
    );
    ```

### Configure the frontend client

The Functions pack installs the SDK and wires the client. You confirm the result and add only what's missing.

1. Open `packages/frontend/src/lib/rayfin-client.ts` and confirm that the following imports appear at the top of the file, alongside the other imports. Add them only if they're missing.

    ```typescript
    import { functionsService } from '@microsoft/rayfin-functions';
    import type { AppFunctionsSchema } from '@rayfin-app/functions/types';
    ```

1. Find `function createClient(config: { ... })` near the bottom of the file. Confirm that its `return RayfinClient.create(...)` block has the following structure. If yours differs, replace only that return block, not the rest of the file.

    ```typescript
    return RayfinClient.create({
        ...config,
        auth: browserSession({ storage: true }),
        services: {
            data: dataService<UniversalAppSchema>(),
            functions: functionsService<AppFunctionsSchema>(),
        },
    });
    ```

    `functions` is inside `services`, alongside `data`. Keep `getRayfinClient`, `resolveClient`, the `createClient` signature, and the configuration-resolution code unchanged.

1. Open `packages/frontend/tsconfig.json` and find its `references` array near the bottom. Confirm that it contains both of the following entries. Add `{ "path": "../functions" }` after the existing shared reference if it's missing.

    ```json
    [
        { "path": "../shared" },
        { "path": "../functions" }
    ]
    ```

1. Open `tsconfig.json` in the project root, not the file inside `packages/functions`, and find its `references` array. Confirm that it includes the following entries. Add `{ "path": "./packages/functions" }` before the frontend reference if it's missing.

    ```json
    [
        { "path": "./packages/shared" },
        { "path": "./packages/data" },
        { "path": "./packages/functions" },
        { "path": "./packages/frontend" }
    ]
    ```

    These examples show only the `references` arrays, not complete configuration files. Preserve all other settings and any additional project references, add commas between array entries, and leave `packages/functions/tsconfig.json` unchanged. If you leave a reference missing, an error states that `types.ts` isn't listed within the frontend project. Don't add the generated file to the frontend's `include` list or edit it to bypass the error.

### Add the greeting component and run the app

1. Create `packages/frontend/src/Greeting.tsx` with the following code. It supplies the frontend call and result display.

    ```tsx
    import { useState } from 'react';
    import { getRayfinClient } from './lib/rayfin-client';

    export function Greeting() {
        const [message, setMessage] = useState('');

        async function greet() {
            try {
                const client = await getRayfinClient();
                setMessage(await client.functions.greet.invoke({ name: 'Ada' }));
            } catch (error) {
                setMessage(error instanceof Error ? error.message : 'Greeting failed.');
            }
        }

        return (
            <section className="p-400 text-foreground">
                <h2 className="mb-400 text-600 font-semibold">Greeting</h2>
                <button
                    type="button"
                    onClick={greet}
                    className="bg-primary text-primary-foreground px-400 py-200 rounded-md"
                >
                    Greet Ada
                </button>
                <p role="status" className="mt-400">{message}</p>
            </section>
        );
    }
    ```

1. In `packages/frontend/src/App.tsx`, replace the starting view's import and `App` component with the following code. Keep any file header and the default export, and leave the template's sign-in setup unchanged.

    ```tsx
    import { Greeting } from './Greeting';

    function App() {
        return <Greeting />;
    }

    export default App;
    ```

1. From the project root, start the local development session.

    ```bash
    npm run dev
    ```

    The command starts the Functions host and the frontend and generates the function types. If Core Tools is missing, the CLI asks for consent to install it.

1. Wait for the initial type-generation pass. Open `packages/functions/src/types.ts` and confirm that `AppFunctionsSchema` lists `greet`, with an input containing `name: string` and an output of `string`.

    If it still lists only `helloWorld`, the schema is stale. Keep the development session running and check its generation output. Don't edit `types.ts`, deploy just to regenerate it, or cast the client to bypass a missing function.

1. Open the local app, sign in, select **Greet Ada**, and confirm that the app displays **Hello, Ada.** If the call returns HTTP 502, check that the local Functions host started successfully.
1. In another terminal at the project root, run the following commands after type generation completes. The first checks that registered handlers match the generated schema. The second checks that the frontend uses that schema correctly.

    ```bash
    npm run validate:functions
    npm run typecheck
    ```

## Store a secret and use it in a function

Anything delivered to the browser is visible to the user. Source code, frontend environment variables, and committed settings files aren't safe places for API credentials. A Rayfin publishable key identifies the app and is safe in the client, but a carrier API key authenticates access to another service. It belongs on the server and must not appear in code, chat, logs, or function responses.

You store a demonstration key as a Rayfin secret and read it in a shipment lookup function. The simulation in this lab checks that a secret is available and returns a status based on the tracking number. It doesn't authenticate with a real carrier. In a production implementation, the function uses the secret in its server-side request to the carrier rather than returning it to the frontend.

### Store the secret

Secrets attach to a deployed app. The deployment in the first section provides the remote endpoint that `secret set` needs. Without that deployment, the command reports `No remote endpoint configured`.

1. Declare the secret. Use a demonstration value, not a real credential.

    ```bash
    npx rayfin secret set CARRIER_API_KEY --describe="API key used by lookupShipment"
    ```

    The `--describe` option uses an equals sign.

1. Enter the value at the masked prompt. The prompt keeps the value out of the command arguments and terminal history.
1. Run `npx rayfin secret list` and confirm that the name appears with a timestamp and no value.
1. Open `rayfin/rayfin.yml`. Confirm that `secrets:` lists the name and description, and that the value isn't there.
1. Confirm that the CLI updated `secrets.generated.ts` in the Functions package. Don't open or edit it.

The CLI stores the value on the deployed app and records only its name and description in `rayfin/rayfin.yml`. The generated secret declarations provide the typed names available to the function, not the secret values. To rotate a deployed value, run `secret set` again with the same name and enter the replacement at the masked prompt. A deployed function fetches secrets on first read and can cache them for a few minutes, so rotation isn't necessarily visible to every invocation immediately.

### Write the function

`ctx.Secrets.CARRIER_API_KEY` reads the declared secret through the typed runtime context. An undeclared name is a TypeScript error.

1. In `packages/functions/src/function_app.ts`, append the following registration after `greet`. Keep the imports, empty `AppSchema`, and `udf` instance.

    ```typescript
    udf.func(
      'lookupShipment',
      async (trackingNumber: string, ctx: RayfinContext<AppSchema>): Promise<{ status: string }> => {
        const apiKey = ctx.Secrets.CARRIER_API_KEY;
        if (!apiKey.trim()) throw new Error('The demonstration carrier key is empty.');
        const tracking = trackingNumber.trim();
        if (!tracking) throw new Error('Enter a tracking number.');
        return { status: tracking.startsWith('DEL') ? 'delivered' : 'in transit' };
      },
      [],
    );
    ```

    The function returns only the status. It never returns or logs the key.

1. For local debugging, open `packages/functions/local.settings.json` and add the following property inside its existing `Values` object. Keep the other settings, and add a comma between properties where needed.

    ```json
    "CARRIER_API_KEY": "local-development-value"
    ```

    Local functions don't receive the deployed secret bag, so `Values` supplies the environment value that the Functions host uses. The scaffold excludes `local.settings.json` from Git. Leave that exclusion in place and use only a demonstration value here.

    When the function reads a secret, the runtime first checks the secrets supplied for that invocation, then falls back to `process.env` for local development. If neither contains a value, it throws an error naming the missing secret. Updating the deployed value doesn't replace the local placeholder.

### Call the function from the app

1. Create `packages/frontend/src/ShipmentLookup.tsx` with the following complete component.

    ```tsx
    import { useState, type FormEvent } from 'react';
    import { FunctionsError } from '@microsoft/rayfin-functions';
    import { getRayfinClient } from './lib/rayfin-client';

    export function ShipmentLookup() {
      const [trackingNumber, setTrackingNumber] = useState('DEMO-001');
      const [message, setMessage] = useState('');
      const [loading, setLoading] = useState(false);

      async function lookup(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        setLoading(true);
        try {
          const client = await getRayfinClient();
          const result = await client.functions.lookupShipment.invoke({ trackingNumber });
          setMessage(`Status: ${result.status}`);
        } catch (error) {
          setMessage(error instanceof FunctionsError
            ? `Function failed: ${error.message}`
            : 'Unable to complete the lookup.');
        } finally {
          setLoading(false);
        }
      }

      return (
        <section className="p-400 text-foreground">
          <h2 className="mb-400 text-600 font-semibold">Shipment lookup</h2>
          <form onSubmit={lookup} className="flex flex-wrap items-end gap-400">
            <label className="flex flex-col gap-200">
              Tracking number
              <input
                value={trackingNumber}
                onChange={(event) => setTrackingNumber(event.target.value)}
                className="border border-border rounded-md px-400 py-200"
                required
              />
            </label>
            <button
              type="submit"
              disabled={loading}
              className="bg-primary text-primary-foreground px-400 py-200 rounded-md disabled:opacity-60"
            >
              {loading ? 'Looking up...' : 'Look up shipment'}
            </button>
          </form>
          <p role="status" className="mt-400">{message}</p>
        </section>
      );
    }
    ```

1. In `packages/frontend/src/App.tsx`, add `import { ShipmentLookup } from './ShipmentLookup';`. Replace only the `App` component with the following code, keeping the existing `Greeting` import and default export.

    ```tsx
    function App() {
      return (
        <>
          <Greeting />
          <ShipmentLookup />
        </>
      );
    }
    ```

1. Restart `npm run dev` so the Functions host loads the new function and regenerates `types.ts`.
1. Submit `DEMO-001` and confirm that the app displays **Status: in transit**. Submit `DEL-001` and confirm that it displays **Status: delivered**. These are simulated results, not real shipment data.

### Verify that the key stays on the server

1. Open the browser developer tools. In the **Network** tab, inspect the request to the function and the response. Confirm that the request contains the tracking number and the response contains only the status, with no key value.
1. Search the frontend bundle in the **Sources** tab for the key value. Confirm that it isn't there.

The value of `CARRIER_API_KEY` exists on the deployed Fabric app, and locally in `local.settings.json` during development. If a function reads a declared secret that has no value, the runtime throws an error that names the secret. A deployed function can briefly use the previous value after rotation because it can cache retrieved values for a few minutes.

## Call the Fabric REST API as the app identity

Fabric expects a Microsoft Entra token rather than the carrier-style API key you used for the shipment lookup. A token is issued for a specific resource, called its audience. The function declares that audience in its context type, and the runtime supplies the corresponding token.

A deployed function has two separate identity paths:

| Access path | Identity used |
| :---------- | :------------ |
| App-owned data through `ctx.getDataClient()` | The signed-in caller, with the caller's entity policies. |
| External resources through `ctx.Tokens` | The app identity, with that identity's source permissions. |

For current Fabric apps, the app identity is the owner of the app item. `services.functions.auth.type: application` applies to external resource tokens, not to the caller's data access. It doesn't make `ctx.getDataClient()` use the app owner's permissions. This lab doesn't create entities. When a function works with app-owned records, it uses `ctx.getDataClient()` to preserve caller policies, and owner fields come from `ctx.user.id`, not from manually decoded access tokens.

Declaring an audience and granting permissions are different actions. The following built-in audiences identify the target resource, not a role assignment:

| Audience | Resource |
| :------- | :------- |
| `Fabric` | Microsoft Fabric REST APIs |
| `Sql` | Fabric SQL endpoints and Azure SQL |
| `Storage` | OneLake and Azure Storage |
| `AzureAI` | Microsoft Foundry endpoints |
| `ADO` | Azure DevOps APIs |

For another Entra-protected resource, a custom audience can be a string literal containing the application ID or an `https://` or `api://` resource URI. It isn't a `/.default` scope. The token is read with the same audience string, such as `ctx.Tokens['api://contoso-api']`. Each API determines which identities and permissions it supports.

### Add the Fabric function

`AudienceType.Fabric` is the second type argument of `RayfinContext`. That annotation declares the resource token that the handler needs. `ctx.Tokens.Fabric` then supplies the token for the Fabric REST API, and the third `udf.func` argument remains `[]`.

1. In `packages/functions/src/function_app.ts`, add `AudienceType` to the existing import from `@microsoft/fabric-user-data-functions`. Keep the `AppSchema`, `udf`, and earlier handlers. Append the following function after `lookupShipment`.

    ```typescript
    udf.func(
      'listWorkspaces',
      async (ctx: RayfinContext<AppSchema, AudienceType.Fabric>): Promise<{ names: string[] }> => {
        const response = await fetch('https://api.fabric.microsoft.com/v1/workspaces', {
          headers: { Authorization: `Bearer ${ctx.Tokens.Fabric}` },
        });
        if (!response.ok) throw new Error(`Fabric API returned ${response.status}`);
        const body = (await response.json()) as { value: { displayName: string }[] };
        return { names: body.value.map((workspace) => workspace.displayName) };
      },
      [],
    );
    ```

    The function returns workspace names only. It never returns the token. The audience declaration doesn't grant workspace access, because the identity that the token represents still needs the permissions that the Fabric API requires. Tokens stay inside the function and must not appear in frontend code, logs, or responses.

1. Create `packages/frontend/src/WorkspaceList.tsx` with the following complete component.

    ```tsx
    import { useState } from 'react';
    import { getRayfinClient } from './lib/rayfin-client';

    export function WorkspaceList() {
      const [names, setNames] = useState<string[]>([]);
      const [error, setError] = useState('');
      const [loading, setLoading] = useState(false);

      async function listWorkspaces() {
        setLoading(true);
        setError('');
        try {
          const client = await getRayfinClient();
          const result = await client.functions.listWorkspaces.invoke();
          setNames(result.names);
        } catch (error) {
          setError(error instanceof Error ? error.message : 'Unable to list workspaces.');
        } finally {
          setLoading(false);
        }
      }

      return (
        <section className="p-400 text-foreground">
          <h2 className="mb-400 text-600 font-semibold">Workspaces</h2>
          <button
            type="button"
            onClick={listWorkspaces}
            disabled={loading}
            className="bg-primary text-primary-foreground px-400 py-200 rounded-md disabled:opacity-60"
          >
            {loading ? 'Loading...' : 'List workspaces'}
          </button>
          {error && <p role="alert" className="mt-400 text-destructive">{error}</p>}
          <ul className="mt-400">
            {names.map((name, index) => <li key={`${index}-${name}`}>{name}</li>)}
          </ul>
        </section>
      );
    }
    ```

1. In `packages/frontend/src/App.tsx`, add `import { WorkspaceList } from './WorkspaceList';`. Replace only the `App` component with the following code. Keep the `Greeting` and `ShipmentLookup` imports and the default export.

    ```tsx
    function App() {
      return (
        <>
          <Greeting />
          <ShipmentLookup />
          <WorkspaceList />
        </>
      );
    }
    ```

1. Restart `npm run dev`. Because the function declares an audience, the local host signs you in as it starts. Complete the sign-in prompt if one appears. The host also regenerates the frontend function types.
1. Sign in to the local app and select **List workspaces**. Confirm that names appear. Locally, the call uses the account you signed in with.

### Identify the app identity

You identify the account that the deployed function uses for `ctx.Tokens.Fabric`. You don't create a separate app registration or workspace identity, and you don't retrieve or copy a token yourself.

1. In the Fabric portal, open **OneLake catalog** and find the `adventure-functions` app in your development workspace. Open its item details and select **Overview**. Check the app item, not its Functions child item.
1. Find **Owner** and identify the account's email address. For the app in this lab, the owner is the account that created the app item during the first deployment, unless ownership has changed.

    The catalog can display an item contact in the **Owner** field. If it shows a contact, or ownership is unclear, ask your workspace administrator to confirm the actual app item owner. A contact or another workspace member isn't necessarily the app identity. For the field's details, see [View item details in the OneLake catalog](https://learn.microsoft.com/fabric/governance/onelake-catalog-item-details#overview-tab).

1. Use the confirmed owner's email address to identify the account in each target workspace's **Manage access** settings. Confirm that this account has the access that the function requires. Don't use the app's name, item GUID, or publishable key as the identity.
1. Write down which identity the deployed function uses for `ctx.Tokens.Fabric`, and which identity `ctx.getDataClient()` uses. The Fabric REST API returns workspaces accessible to the app owner, while the app's own data client preserves the signed-in caller's entity policies.

## Deploy and verify the functions

Locally, `ctx.Tokens` uses the account you sign in with when the Functions host starts. After deployment, it uses the app identity. A successful local query therefore doesn't establish that the deployed identity has permission to run it.

1. Stop the local development session, and then deploy the app and confirm that it's healthy.

    ```bash
    npx rayfin up --dry-run
    npx rayfin up
    npx rayfin up status
    ```

1. Open the deployed app by using the URL that `rayfin up` prints. Submit `DEMO-001` in **Shipment lookup** and confirm that it returns the simulated **in transit** status. Select **List workspaces** and confirm that it returns workspace names.
1. Compare the deployed result with the local one. The list can differ if the app identity can see different workspaces than the account you used locally.
1. If the deployed call returns an authorization error, the app identity lacks access. Ask the workspace administrator to grant the lowest suitable role to the owner account you identified, and then call the function again. If access is already sufficient, no permission change is needed.

> **Note**: Record any role assignment that you add, so that you can remove it in the clean-up section.

## Diagnose a failure that appears only after deployment

You now apply what you learned about identities without step-by-step instructions. The following report supplies the scenario and all the facts needed for the diagnosis. You don't need a second user or a teammate's project.

![Diagram of listTeamItems returning item metadata locally but HTTP 403 Forbidden after deployment with unchanged code.](../media/06-local-deployed-function-failure.png)

A teammate built a function named `listTeamItems` that reads item metadata from the team's Fabric workspace through the Fabric REST API. The code declares `AudienceType.Fabric` and reads `ctx.Tokens.Fabric`. It works every time during `npm run dev`. After a colleague runs `npx rayfin up`, every call from the deployed app fails with an HTTP 403 error from the Fabric API. The teammate checked that the code returns no token and logs no secret.

Other facts you have:

- The teammate has Member access to the team's workspace.
- The colleague owns the Fabric app item and deploys it from a different workspace.
- The colleague has no access to the team's workspace.

1. Identify which identity makes the Fabric call locally, and which identity makes it after deployment.
1. Identify the missing permission, and on which resource.
1. Propose the narrowest correction. Name the identity, the resource, and the level of access.
1. State how you would verify the correction against the deployed function, and what you wouldn't change.

> **Tip**: A local call uses the account you signed in with, a deployed call uses the app identity, and declaring an audience doesn't grant permissions.

Compare your answers with the expected diagnosis:

- **Identities:** Locally, the call uses the teammate's account, which has Member access. After deployment, it uses the app identity, which is the colleague who owns the app item.
- **Missing permission:** The app identity needs access to the team's workspace, at the lowest level that allows reading item metadata. The teammate's own access doesn't transfer to the app identity.
- **Fix:** Grant the app identity the lowest suitable role on the team's workspace. Don't widen the function's audience, don't move the token to the frontend, and don't weaken caller policies on app data.
- **Verification:** Redeploy if needed, call the deployed function, and confirm the response. Test the deployed function, because local success doesn't prove the app identity has access.

## Summary

In this lab, you created a Fabric app and confirmed that Functions deploy in your workspace. You scaffolded and ran a function locally, stored a secret that stays on the server, and called the Fabric REST API through an audience as the app identity. You deployed the app, compared the local and deployed identities, and diagnosed a failure that appears only after deployment.

You have successfully completed this lab.

## Clean up

If you've finished exploring, remove what this lab created. Remove the secret first, because the command needs the deployed app.

1. Stop the local development session if it's still running.
1. From the project root, delete the demonstration secret.

    ```bash
    npx rayfin secret delete CARRIER_API_KEY
    ```

1. If you added a role assignment in the deployment section, open the workspace's **Manage access** settings in the Fabric portal and remove that role assignment.
1. In the Fabric portal, open your development workspace and delete the `adventure-functions` app item.
1. Check for any child items that remain from the app, such as the Functions item, and delete them. Don't delete unrelated workspace items.
1. Close editor windows and terminals that use the project, and delete the local `adventure-functions` folder. The folder includes the lab-only `local.settings.json` setting.
