---
lab:
    title: 'Deploy a first Fabric app'
    description: 'Scaffold a Fabric app with the Rayfin CLI, run it against a Fabric-hosted backend, deploy it to Microsoft Fabric, and verify the deployment.'
    level: 200
    duration: 26
    islab: true
    primarytopics:
        - Microsoft Fabric
        - Fabric Apps
        - Rayfin CLI
---

# Deploy a first Fabric app

In this exercise, you scaffold the Adventure Works Cycles sales dashboard as a Fabric app. You create the project with the Rayfin CLI, run it in a development session against a backend that runs in Fabric, and then publish the production frontend to Fabric hosting. Finally, you verify the deployment and compare the hosted app with your local session.

A Fabric app is a managed Fabric item. Deploying a first app shows you which parts run on your machine, which parts run in Fabric, and whether your tenant, workspace, and capacity are ready for Fabric Apps.

In this exercise, you will:

- Confirm that your tenant, workspace, and tools are ready for Fabric Apps
- Scaffold a Universal App with the Rayfin CLI and identify its key files
- Sign in with the Rayfin CLI and run the app in a development session
- Preview and publish the app with `rayfin up`, and verify the deployment
- Clean up the app and local project

This exercise should take approximately **26** minutes to complete. The optional challenge takes approximately 3 more minutes.

> **Note**: Fabric Apps and the Rayfin CLI are actively developed. Some output and portal screens might differ slightly from the examples in this exercise.

## Prerequisites

To complete this exercise, you need:

- Access to a Microsoft Fabric tenant where a Fabric administrator enabled the **Fabric Apps** tenant setting. Without a tenant, you can start a [Fabric trial](/fabric/fundamentals/fabric-trial), and an administrator must still enable the **Fabric Apps** tenant setting.
- A Fabric workspace where you have the Contributor, Member, or Admin role, assigned to a Fabric trial or paid capacity in a region where Fabric Apps is available.
- [Node.js](https://nodejs.org/) 24 installed locally. The Rayfin CLI supports Node.js 20, 22, and 24, and the default project template needs 22.13 or later.
- A code editor, such as [Visual Studio Code](https://code.visualstudio.com/), and a terminal.
- A web browser.

> **Important**: A trial capacity allows only a few SQL databases, and each Fabric app creates a SQL database child item. The **Clean up** section of this exercise removes the app so it doesn't count against that limit.

## Check your environment

Before you create the project, confirm each requirement. These checks prevent most first-run failures.

1. Confirm that a Fabric administrator enabled the **Fabric Apps** tenant setting for you. If you can't create Fabric Apps items, ask an administrator.
1. In the [Fabric portal](https://app.fabric.microsoft.com), open a workspace where you have the Contributor, Member, or Admin role. Confirm that the workspace is assigned to a Fabric trial or paid capacity. If you don't have a capacity, see [Fabric trial capacity](/fabric/fundamentals/fabric-trial).
1. Confirm that the capacity region supports Fabric Apps. Check [Fabric region availability](/fabric/admin/region-availability), because Fabric Apps isn't available in every region yet.
1. In a terminal, run `node --version`. The output starts with `v24` if you use the recommended version.

## Scaffold the project

Use the Rayfin CLI to create a project from the default template.

1. In a terminal, go to the folder where you keep projects.
1. Run the scaffold command. Replace `<workspace-name>` with the name of your workspace.

    ```bash
    npm create @microsoft/rayfin@latest -- adventure-dashboard --workspace <workspace-name>
    ```

    At **How would you like to start?**, select **Use default template** and press Enter. This creates a Universal App. Answer any prompts that remain.

1. Go to the new folder, install dependencies, and open the folder in your editor.

    ```bash
    cd adventure-dashboard
    npm install
    ```

    This installs the project's dependencies, including the Rayfin CLI and SDK packages used by the template. You don't need to install the CLI globally.

    You should see scaffold output similar to the following example. Your folder path, workspace name, and Node.js version might differ. The **Project created successfully!** message confirms that scaffolding completed.

    ```text
    ~/git/fabric-apps  node --version
    v24.22.3
    ~/git/fabric-apps  npm create @microsoft/rayfin@latest -- adventure-dashboard --workspace fabric-apps-workspace

    > npx
    > 'create-rayfin' adventure-dashboard --workspace fabric-apps-workspace

    ? How would you like to start? ✨ Use default template
     ____              __ _
    |  _ \ __ _ _   _ / _(_)_ __
    | |_) / _` | | | | |_| | '_ \
    |  _ < (_| | |_| |  _| | | | |
    |_| \_\__,_|\__, |_| |_|_| |_|
                |___/
    Let's create your project.

    🔖 Project name: adventure-dashboard

    🚀 Creating project "adventure-dashboard" (adventure-dashboard) from "✨ Use default template" template

    ✔ ✅ Template files copied
    ✔ ✅ Template customized
    ✔ ✅ Dependencies installed
    ✔ ✅ Scaffolding files synchronized

    🎉 Project created successfully!

    Next steps:

    cd adventure-dashboard
    npx rayfin dev

    📌 Persisted Fabric environment overrides into rayfin/.env
    ```

### Identify the key files

Review the files that define the app's services and frontend.

1. Open `rayfin/rayfin.yml`. Find `services.staticHosting` and note its `path` value. It points to the frontend package.
1. In the same file, find `services.data`. The value of `enabled` is `false` because data is opt-in in a Universal App.
1. Expand `packages/`. Find the `frontend`, `data`, and `shared` folders.
1. Open the `package.json` in the project root. Find the `dev` script and confirm that it runs `rayfin dev`.

Your `rayfin/rayfin.yml` file should look similar to this example:

```yaml
id: adventure-dashboard
name: adventure-dashboard
version: 1.0.0
services:
    auth:
        enabled: true
        fabric:
            enabled: true
            externalEntraExchange: true
        password:
            enabled: false
        allowedRedirectUris:
            - http://localhost:5173
    data:
        enabled: false # Data is opt-in; this template starts with it disabled.
        path: packages/data
        buildCommand: npm run build
    staticHosting:
        enabled: true
        path: packages/frontend # Frontend package used for static hosting.
        folder: dist
        buildCommand: npm run build:fabric
        indexDocument: index.html
        assetAccess: protected
        embedded:
            only: false
```

## Sign in and start the development loop

Sign in with the Rayfin CLI and run the app in a development session. In this session, the backend runs in Fabric and the frontend runs on your machine.

1. Open a terminal in the `adventure-dashboard` project folder. If you're still in the parent folder where you scaffolded the app, run:

    ```bash
    cd adventure-dashboard
    ```

1. Sign in to Fabric from the CLI. A browser window opens for Microsoft Entra ID sign-in.

    ```bash
    npx rayfin login
    ```

    Run this command from the project root so npm uses the `rayfin` executable installed with `@microsoft/rayfin-cli`. Outside the project, npm might try to download a different package named `rayfin` and return a package-not-found error.

    After you complete browser sign-in, you should see output similar to the following example. The email address is fictional, and the tenant ID and expiration value are placeholders.

    ```text
    ~/git/fabric-apps  cd adventure-dashboard
    ~/git/fabric-apps/adventure-dashboard  npx rayfin login
    🔑 Opening browser for sign-in...

    ✅ Signed in successfully
       User:      developer@example.com
       Tenant:    <tenant-id>
       Expires:   <expiration-date-and-time>
    ```

    The browser displays a sign-in confirmation. Return to the terminal and wait for **Signed in successfully** before continuing.

    ![Screenshot of the Rayfin CLI browser confirmation showing Sign-in received and asking you to return to the terminal to finish signing in.](../media/01-command-line-sign-in-confirmation.png)

    If sign-in fails because the operating system keychain isn't available, you can add `--encryption-fallback-enabled` in a development container. That option stores tokens in plaintext, so don't use it on a personal machine.

1. Start the development loop. The `dev` script runs `rayfin dev`, not plain Vite.

    ```bash
    npm run dev
    ```

1. If the CLI asks which workspace to use, choose the workspace you used when you scaffolded the project. If it asks for consent to provision the backend, accept.

1. Wait for the terminal to print the local URL. The preferred port is `5173`.

    On the first run, you should see output similar to the following example. Your workspace name, Vite version, and startup time might differ. The **Created Fabric backend** message confirms backend provisioning, and **Local** shows the URL for your frontend.

    ```text
    ~/git/fabric-apps/adventure-dashboard  npm run dev

    > adventure-dashboard@0.0.0 dev
    > rayfin dev

    ? Choose a Fabric workspace for this deployment: Select existing workspace
    ? Which Fabric workspace should the "adventure-dashboard" backend live in? fabric-apps-workspace
    Preparing Fabric backend "adventure-dashboard" in "fabric-apps-workspace"...
    Created Fabric backend "adventure-dashboard" in "fabric-apps-workspace".

    > @rayfin-app/frontend@0.0.0 dev
    > vite


      VITE v8.3.8  ready in 1037 ms

      ➜  Local:   http://localhost:5173/
      ➜  Network: use --host to expose
    ```

1. Open the local URL in a browser. The template signs you in with your `rayfin login` session when the app has protected hosting. If the app shows a sign-in prompt instead, sign in with your Fabric account.

    You should see the default Fabric Apps home page, similar to the following screenshot.

    ![Screenshot of the default Fabric Apps home page with tiles for screens, insights, business rules, records, secure actions, data, and appearance.](../media/01-fabric-app-home.png)

> **Note**: The first run provisions the app backend in Fabric and creates an app item in your workspace, so it takes longer than later runs. Seeing this item in the portal doesn't mean the production frontend has been published. During this development session, the backend runs in Fabric, but you open the frontend at the local URL. Later in this exercise, `rayfin up` builds and publishes the frontend to Fabric hosting.

### Identify what runs where

1. Read the terminal output from `rayfin dev`. It signs in, provisions or reuses the backend in Fabric, applies settings from `rayfin/rayfin.yml`, writes `rayfin/.env`, and then starts the frontend. For the full list of startup steps, see [Develop locally](https://rayfin.ai/docs/start/develop-locally).

1. In a second browser tab, open the Fabric portal and the workspace. Find `adventure-dashboard`, listed with the **App** type.

    The `adventure-dashboard` app item appears after `rayfin dev` provisions the backend. Its presence doesn't mean the production frontend has been published.

    ![Screenshot of the fabric-apps-workspace in the Fabric portal showing adventure-dashboard listed as an App item.](../media/01-fabric-app-portal.png)

1. Open `rayfin/.env`. Find the `RAYFIN_PUBLIC_*` values, such as the API URL and workspace ID. These values point your local frontend at the Fabric backend.

    Your file should look similar to this anonymized example. The region, tenant ID, workspace ID, item ID, and publishable key are placeholders. Keep the values generated for your own project.

    ```dotenv
    # Rayfin environment configuration
    # Auto-managed by `rayfin dev` and `rayfin up` - safe to hand-edit.

    RAYFIN_WORKSPACE_NAME=fabric-apps-workspace
    RAYFIN_PUBLIC_API_URL=https://<region>.pbidedicated.windows.net/v1/tenants/<tenant-id>/workspaces/<workspace-id>/appbackends/<item-id>/BaaSService/
    RAYFIN_PUBLIC_PUBLISHABLE_KEY=<publishable-key>
    RAYFIN_PUBLIC_ITEM_ID=<item-id>
    RAYFIN_PUBLIC_WORKSPACE_ID=<workspace-id>
    RAYFIN_PUBLIC_TENANT_ID=<tenant-id>
    RAYFIN_PUBLIC_PORTAL_URL=https://app.fabric.microsoft.com
    RAYFIN_PUBLIC_FRONTEND_PORT=5173
    ```

`rayfin dev` provisions or reuses the backend in Fabric, but never builds or uploads the production frontend. Keep using the local URL to view the frontend until you publish it with `rayfin up`.

### Stop the session

1. Press **Ctrl+C** in the terminal to stop the local frontend. The Fabric backend is durable, so stopping the session doesn't delete it.
1. In the Fabric portal, refresh the workspace and confirm that the `adventure-dashboard` app item is still listed.

The frontend dev server runs locally. The backend (database, authentication, and API) runs in Fabric. The app item stays in the workspace after you stop the session.

## Preview and deploy the app

The app item and its backend already exist in Fabric. Now publish the frontend to Fabric hosting.

1. In the project folder, preview what a deployment does without changing anything.

    ```bash
    npx rayfin up --dry-run
    ```

    Read the output. A dry run validates your local inputs and resolves the target workspace without creating or changing anything.

    You should see output similar to this anonymized example. The project path and workspace ID are placeholders, and package versions might differ. The listed operations are planned work, not changes that have already occurred.

    ```text
    ~/git/fabric-apps/adventure-dashboard  npx rayfin up --dry-run
    👀 Found Rayfin project root: <project-path>/adventure-dashboard

    🔍 DRY RUN MODE - No resources will be created or modified

    Workspace: "fabric-apps-workspace" (ID: <workspace-id>)

    Planned operations:
        ✓ Reuse the recorded workspace and keep its current capacity
        ✓ Create or reuse Rayfin item "adventure-dashboard" (AppBackend)
        ✓ POST runtime settings (auth=true, data=false)
        ✓ Declare package versions:
                • @microsoft/rayfin-auth 2.0.1
                • @microsoft/rayfin-cli 2.0.1
        ✓ Build, package, and deploy static content
        ✓ Persist deployment metadata to rayfin/.deployments.json
    ```

1. Deploy the app.

    ```bash
    npx rayfin up
    ```

    The command builds and deploys the static frontend, syncs your settings, and applies any pending schema changes in one step. If it asks for a workspace, choose the same workspace as before. It reuses the app item created by `rayfin dev`; if the item doesn't exist, it creates it.

    A successful deployment produces output similar to this anonymized example. Paths, identifiers, the publishable key, and generated hostnames are placeholders. The `staticHosting: success` result confirms that the frontend was published. Use the real portal and app URLs printed by your own deployment.

    ```text
    ~/git/fabric-apps/adventure-dashboard  npx rayfin up
    👀 Found Rayfin project root: <project-path>/adventure-dashboard
    ✅ Updated rayfin.yml configuration

    Component results:
        runtime: success
        data: disabled
        storage: disabled
        connectors: disabled
        staticHosting: success
        functions: disabled

    📝 Deployment details:
        - Rayfin Item Name: adventure-dashboard
        - Rayfin Item ID: <item-id>
        - Endpoint: https://<region>.pbidedicated.windows.net/v1/tenants/<tenant-id>/workspaces/<workspace-id>/appbackends/<item-id>/BaaSService/
        - Fabric Workspace: <workspace-id>
        - Portal: https://app.fabric.microsoft.com/groups/<workspace-id>/appbackends/<item-id>?ctid=<tenant-id>
        - Publishable Key: <publishable-key>
        - Static Hosting URL: https://<app-hostname>.webapp.fabricapps.net

    🎉 Project "adventure-dashboard" is now deployed to Fabric!
         • Open in Fabric portal: https://app.fabric.microsoft.com/groups/<workspace-id>/appbackends/<item-id>?ctid=<tenant-id>
         • Your app is live at: https://<app-hostname>.webapp.fabricapps.net
    ```

    If the command returns a 401 or 403 error, run `npx rayfin login` again and retry.

## Verify the deployment

Check the deployment state and compare the hosted app with your development session.

1. Check the deployment state.

    ```bash
    npx rayfin up status
    ```

    Add `--json` if you want machine-readable output.

1. After a successful deployment, the CLI prints the hosted app URL and a link to the item in the Fabric portal. The `rayfin up status` output also includes the hosting URL. Open both links.

    In the status output, find **Portal** for the Fabric item, **Static app** for the published frontend, and **Endpoint** for the backend API. This abbreviated example uses placeholders; use the actual URLs printed by your command.

    ```text
    Rayfin Cloud Deployment Status
    Project: adventure-dashboard

    Deployment
        Endpoint:   https://<region>.pbidedicated.windows.net/v1/tenants/<tenant-id>/workspaces/<workspace-id>/appbackends/<item-id>/BaaSService/
        Portal:     https://app.fabric.microsoft.com/groups/<workspace-id>/appbackends/<item-id>?ctid=<tenant-id>
        Static app: https://<app-hostname>.webapp.fabricapps.net
    ```

1. In the portal, confirm that the `adventure-dashboard` app item is present.
1. Open the hosted app URL in a private browser window.
1. Note the sign-in behavior. The template sets `services.staticHosting.assetAccess` to `protected`, so loading the app requires Fabric sign-in.
1. Compare the hosted app with the local one. The frontend served from the hosted URL comes from the production build that `rayfin up` uploaded.

## Challenge (optional)

Combine what you practiced without step-by-step instructions. You change the frontend, deploy it, and confirm the change on the hosted app.

1. Make a small, visible change to the frontend in `packages/frontend`. For example, change the heading or empty-state text in the main app component to **Regional sales dashboard**.
1. Preview the deployment, deploy it, and confirm that the deployment is healthy.
1. Open the hosted app URL and confirm that your change appears.

    If you changed the heading to **Regional sales dashboard**, your updated app should look similar to this example.

    ![Screenshot of the updated Fabric Apps home page showing the heading Regional sales dashboard above the template's feature tiles.](../media/01-fabric-app-updated.png)

If you need a hint: the command sequence is the same one you used earlier in this exercise. You only changed frontend code, so you can also redeploy only the static content with `npx rayfin up staticapp deploy`. If the CLI reports that it skipped the static upload because nothing changed, confirm that you saved your edit, or run `npx rayfin up --force-static-deploy`.

## Summary

In this exercise, you scaffolded a Fabric app with the Rayfin CLI, ran it in a development session with the frontend on your machine and the backend in Fabric, and deployed it to Fabric hosting with `rayfin up`. You verified the deployment with `rayfin up status` and compared the hosted app with the local session.

You have successfully completed this exercise.

## Clean up

If you've finished exploring, delete what you created in this exercise. Trial capacities allow only a few SQL databases, and each Fabric app creates a SQL database child item.

1. In the Fabric portal, open your workspace and delete the `adventure-dashboard` app item.
1. Confirm that no child items for the app remain in the workspace. Delete any that do.
1. Delete the local `adventure-dashboard` project folder.
