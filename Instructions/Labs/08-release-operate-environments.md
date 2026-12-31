---
lab:
    title: 'Release and operate a Fabric app across environments'
    description: 'Deploy a Fabric app to development and production workspaces, automate deployment with a protected GitHub Actions workflow, review sharing, and monitor and diagnose the app.'
    level: 300
    duration: 28
    islab: true
    primarytopics:
        - Microsoft Fabric
        - Fabric Apps
        - GitHub Actions
---

# Release and operate a Fabric app across environments

Releasing an app to production is a controlled move between environments, not a single deploy command. In this exercise, you create a starter Fabric app for Adventure Works Cycles and release it through separate development and production workspaces by using the Rayfin CLI. You then automate the release with a protected GitHub Actions workflow, review how sharing works, and use App Metrics to monitor and diagnose the app.

In this exercise, you will:

- Create development and production workspaces and deploy a starter app to both
- Preview a production deployment and verify the active deployment target
- Build a GitHub Actions workflow that signs in with a service principal and protects production
- Review how sharing grants access to the app
- Read App Metrics, diagnose failures by layer, and make a release decision from evidence

This exercise should take approximately **28** minutes to complete.

> **Note**: Some of the technologies used in this exercise are in preview or in active development. You may experience some unexpected behavior, warnings, or errors.

## Prerequisites

This exercise is self-contained. You don't need an app or resources from another exercise or module. To complete this exercise, you need:

- A Microsoft Fabric account in a tenant where Fabric Apps is enabled.
- Access to a Fabric trial or paid capacity, permission to create workspaces, and permission to assign those workspaces to the capacity. Ask your administrator for help if you don't have these permissions.
- A Fabric tenant setting that allows service principals to use Fabric APIs, enabled by your Fabric administrator.
- Permission to register applications in Microsoft Entra ID.
- A [GitHub](https://github.com) account where you can create a repository.
- [Node.js 24](https://nodejs.org) with npm, [Visual Studio Code](https://code.visualstudio.com/), and a Bash terminal.
- [Git](https://git-scm.com/downloads) and the [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) installed on your local machine.

A trial capacity allows only a few SQL databases, and each deployed app creates one. Ensure that your capacity has room for two app deployments. Use only test data in this exercise. Never paste a secret value into a file, a prompt, or an issue.

## Create the workspaces

You use separate workspaces for development and production, so each holds its own app item, database, and data.

1. Open the [Fabric portal](https://app.fabric.microsoft.com), and sign in with your Fabric account.
1. Select **Workspaces**, and then **New workspace**. Name the workspace **Adventure Works Dev**.
1. In the workspace's license settings, select your Fabric trial or paid capacity, and save the workspace. If you can't assign a capacity, ask your administrator to do so before you continue.
1. Repeat the process to create **Adventure Works Prod** on the capacity. This is a practice production workspace, not a workspace that serves real users.

## Create a starter app

Create a new starter app that you deploy to both workspaces.

1. Open Visual Studio Code and a Bash terminal in a local folder where you keep your projects. Use a new folder name so that you don't overwrite an existing app.
1. Create a project from the CLI's bundled default template without installing its dependencies yet.

    ```bash
    npm exec --package=@microsoft/rayfin-cli@2.0.1 -- rayfin init adventure-release-lab --template blankapp --skip-install
    ```

    If prompted, use **adventure-release-lab** as the project name. The default template supplies an authenticated welcome page and the configuration needed to deploy it. You don't need to add connectors, functions, or custom app features.

1. Enter the generated folder, and install its dependencies.

    ```bash
    cd adventure-release-lab
    npm install
    ```

1. Open the generated folder in Visual Studio Code, and run the build from its root terminal.

    ```bash
    npm run build
    ```

    Confirm that the build succeeds before you deploy. Run all remaining CLI commands from this project root, which contains `package.json` and the `rayfin` folder.

## Deploy to development

Deploy the app to the development workspace first.

1. Sign in, and deploy to the development workspace.

    ```bash
    npm exec -- rayfin login
    npm exec -- rayfin up --workspace "Adventure Works Dev"
    npm exec -- rayfin up status
    ```

1. If the CLI asks for consent to create or reuse an item, or to assign capacity, accept for the development workspace only.
1. In the Fabric portal, open the development workspace and confirm that the app item exists. Open the app, sign in if prompted, and confirm that its welcome page appears.

The status command reports a healthy deployment, and the development workspace contains one app item.

## Preview and deploy to production

A dry run confirms the target before you change anything. Use it before every production deployment.

1. Preview the production deployment, and read the output.

    ```bash
    npm exec -- rayfin up --workspace "Adventure Works Prod" --dry-run
    ```

    Example output follows. The local path and workspace ID are anonymized. Your output can differ by CLI version and project configuration.

    ```text
    👀 Found Rayfin project root: /Users/learner/projects/adventure-release-lab

    🔍 DRY RUN MODE - No resources will be created or modified

    Workspace: "Adventure Works Prod" (ID: 00000000-0000-0000-0000-000000000000)

    Planned operations:
      ✓ Check whether the target workspace has usable Fabric capacity
      ✓ Select one premium capacity automatically or ask when several are available
      ✓ Start a Fabric trial if required
      ✓ Require confirmation before assigning the selected or trial capacity
      ✓ Create or reuse Rayfin item "adventure-release-lab" (AppBackend)
      ✓ POST runtime settings (auth=true, data=false)
      ✓ Declare package versions:
          • @microsoft/rayfin-auth 2.0.1
          • @microsoft/rayfin-cli 2.0.1
      ✓ Build, package, and deploy static content
      ✓ Persist deployment metadata to rayfin/.deployments.json
    ```

    A dry run validates inputs and resolves the workspace. It doesn't deploy or change anything.

1. Confirm that the resolved target is the production workspace. If it isn't, stop and fix the name. Copy the workspace ID from the output, because you need it when you configure the workflow.
1. Deploy to production, and confirm health.

    ```bash
    npm exec -- rayfin up --workspace "Adventure Works Prod"
    npm exec -- rayfin up status
    ```

    Don't pass `--force`. If the CLI blocks a destructive change, stop and review it.

The production workspace now contains its own app item, separate from the development item. Open that app in the Fabric portal, and confirm that its welcome page also appears.

## Verify the active target

The CLI records each deployment locally, and you can switch between them.

1. List the recorded deployments, and note the name that the CLI prints for each one.

    ```bash
    npm exec -- rayfin up list
    ```

1. Switch to the development deployment by using the name from the list, and check the status. Replace the placeholder, including its angle brackets, with the recorded workspace name. Keep quotation marks around names that contain spaces.

    ```bash
    npm exec -- rayfin up switch "<development-name-from-list>"
    npm exec -- rayfin up status
    ```

1. Open `rayfin/.env`, and note the development target's public configuration values. Switch back to production, and check the status again.

    ```bash
    npm exec -- rayfin up switch "<production-name-from-list>"
    npm exec -- rayfin up status
    ```

1. Check `rayfin/.env` again. Its values now point at the production deployment.

The dry run let you confirm the target before you changed it. `rayfin/.env` is a local pointer to the active deployment, so it reflects your last switch. It isn't a source of truth about which workspace serves production users.

## Create a service principal

A workflow can't complete an interactive browser sign-in, so it signs in with a service principal. Run the following commands in the same Bash terminal session.

1. Sign in to the tenant that contains your Fabric workspaces. Replace `<tenant-id>` with that tenant's ID. An Azure subscription isn't required for these commands.

    ```bash
    az login --tenant "<tenant-id>" --allow-no-subscriptions
    ```

1. Create a single-tenant app registration, and save its application ID in a shell variable.

    ```bash
    APP_ID=$(az ad app create \
       --display-name "adventure-release-lab-deploy" \
       --sign-in-audience AzureADMyOrg \
       --query appId --output tsv)
    ```

1. Create the service principal that represents this application in your tenant.

    ```bash
    az ad sp create --id "$APP_ID"
    ```

1. Create a client secret that expires after one year. The `--append` option preserves existing credentials.

    ```bash
    az ad app credential reset \
       --id "$APP_ID" \
       --append \
       --display-name "github-actions" \
       --years 1 \
       --query password --output tsv
    ```

    This command prints the secret value. Enter it directly into the GitHub environment secrets when you configure them later in this exercise. Don't share the terminal output or save it in the repository. Use the application ID stored in `APP_ID` for `FABRIC_CLIENT_ID`, the printed secret for `FABRIC_CLIENT_SECRET`, and the tenant ID from your sign-in command for `FABRIC_TENANT_ID`. Run `echo "$APP_ID"` to print the application ID.

1. In the Fabric portal, grant **adventure-release-lab-deploy** the **Contributor** role on both workspaces. Creating the app registration doesn't grant these permissions.

## Create the repository and workflow

The workflow combines several protections. A GitHub environment holds each target's secrets, a `production` environment requires approval, a concurrency group serializes runs per target, a dry run precedes each deployment, and `--force` stays behind a manual input that defaults to off.

1. In GitHub, create a new repository named **adventure-release-lab** without a README, `.gitignore`, or license. Select **Public**, because required reviewers for environments are available for private repositories only on certain GitHub plans.
1. Get the workflow file from the lab repository. In your Bash terminal, in the **adventure-release-lab** project folder, clone the lab repository next to your project, and copy the workflow into the project. Alternatively, download the repository from `https://github.com/MicrosoftLearning/mslearn-fabric-apps` and copy `Labfiles/08-release-operate-environments/deploy.yml` to `.github/workflows/deploy.yml` in your project.

    ```bash
    git clone https://github.com/MicrosoftLearning/mslearn-fabric-apps.git ../mslearn-fabric-apps
    mkdir -p .github/workflows
    cp ../mslearn-fabric-apps/Labfiles/08-release-operate-environments/deploy.yml .github/workflows/deploy.yml
    ```

1. Open `.github/workflows/deploy.yml`, and confirm each protection:
    - `workflow_dispatch` is the only trigger, and the `force` input defaults to `false`.
    - The `concurrency` group includes `inputs.target`, and `cancel-in-progress` is `false`.
    - `environment: ${{ inputs.target }}` selects a GitHub environment.
    - `actions/setup-node` uses Node.js 24.
    - Only the sign-in step reads the three service principal secrets.
    - The sign-in command includes `--encryption-fallback-enabled` for the disposable GitHub-hosted Ubuntu runner. Your security policy must permit unencrypted local token storage, and the workflow doesn't cache or upload authentication files.

1. Commit the project, and push it to the repository. Replace `<your-github-account>` with your GitHub user name. If the folder is already a Git repository, `git init` reinitializes it without losing history.

    ```bash
    git init
    git add .
    git commit -m "Add Fabric app and deployment workflow"
    git branch -M main
    git remote add origin https://github.com/<your-github-account>/adventure-release-lab.git
    git push -u origin main
    ```

    The `.gitignore` file from the template keeps `rayfin/.deployments.json`, `rayfin/.env`, and `rayfin/.env.secrets` out of the repository.

## Configure environments, secrets, and variables

1. In the repository settings, create two GitHub environments named `development` and `production`.
1. In the `production` environment, add required reviewers, and limit deployments to the `main` branch.
1. In each environment, add the secrets `FABRIC_CLIENT_ID`, `FABRIC_CLIENT_SECRET`, and `FABRIC_TENANT_ID`. Enter the values in the GitHub interface only.
1. In each environment, add a variable named `FABRIC_WORKSPACE_ID` with that environment's workspace GUID. It's an identifier, not a secret. Use the ID that you copied from the production dry run. To get the development ID, run `npm exec -- rayfin up --workspace "Adventure Works Dev" --dry-run` and copy the ID from its output.

The `production` environment now requires an approval before any job that targets it starts, and each environment resolves its own workspace.

## Review and run the workflow

Answer each question in a sentence, and then compare your answers with the ones that follow.

1. Which setting prevents two deployments from running against production at the same time, and why doesn't it block a development deployment?
1. Which step stops a deployment that targets the wrong workspace?
1. What must a person do before a destructive schema change can deploy to production?
1. Where could a secret leak if you moved the service principal values from the sign-in step to the job `env`?

Your answers should match these:

1. The `concurrency` group serializes runs per `inputs.target`, so production runs queue behind each other while development runs use a different group.
1. The dry-run step prints the resolved target before the deploy step changes anything.
1. A person must set the `force` input to true and approve the `production` environment.
1. The values would reach every step, including `npm ci` and its install scripts, and a mistake could write them into logs.

The workflow uses `--yes` and `--workspace-id` because a workflow can't answer prompts, and the explicit target prevents it from depending on a local default. The `force` input is manual so that a destructive change needs a conscious decision on each run.

Now run the workflow against development:

1. In the GitHub repository, select **Actions**, select the **Deploy Fabric app** workflow, and then select **Run workflow**.
1. Set **Environment to deploy to** to `development`, leave **Allow destructive schema changes that can lose data** cleared, and run the workflow.
1. In the run log, confirm that the sign-in step succeeds, the preview names the development workspace, and the verify step reports a healthy deployment.

Don't run the workflow against production in this exercise.

## Review sharing

You review what a share involves without sending a grant.

1. In the Fabric portal, open the app item in the development workspace, and select **Share**.
1. Confirm that the dialog grants **View and Execute** permissions by default. Leave the optional **Share** checkbox cleared.

    ![Screenshot of the Grant recipients access dialog showing default View and Execute permissions, the optional Share checkbox, and notification options.](../media/08-grant-recipient-access.png)

1. If you have a test recipient in your organization, select them by name or email address. Review any related items and the permissions offered for each. Don't select **Grant**.
1. Close the dialog without sending the share.

Your starter app has no connectors, so it might not show any related items. When an app has delegated connections, users need access to those sources. Application-authenticated sources aren't presented for per-user grants.

## Read app metrics

App Metrics is built into the Fabric portal and needs no instrumentation in your code. You need Write permission on the app to open it.

1. Open your app in the development workspace. Sign in, load a few screens, and run a few queries.
1. In the Fabric portal, open the app item. Select **Manage app** if you're viewing the running app, and then select **Metrics**.
1. On the **App** tab, set the time range to **Last 24 hours**, and find the sign-in and app load counts. On the **Database** tab, find the query count and query error count.

    ![Screenshot of the Fabric App Metrics page with the App tab selected, showing sign-in counts and app load charts for the last 30 days.](../media/08-fabric-apps-metrics.png)

Charts use UTC and completed intervals, so activity from the current hour doesn't appear until that hour completes. If the cards are empty, continue with the exercise and check them again later. The sign-in, app load, and query counts reflect your activity from completed hours.

## Diagnose reported failures

Four reports reached the Adventure Works team. For each report, name the layer, the first check, and the narrowest fix. Don't change a lower layer to compensate for a higher one.

| # | Report |
|:--|:-------|
| 1 | `rayfin up` in the pipeline returns HTTP 403 for the production workspace. |
| 2 | A manager reports that the sign-in popup never appears on the production URL, and the browser console shows `TAB_BLOCKED`. |
| 3 | A new `Vendor` entity returns an internal server error after a deployment that reported success. |
| 4 | `npx rayfin secret set CARRIER_API_KEY` returns a permission denied error after you promote the app to production. |

Your answers should match these:

1. **Deployment layer.** Run `npx rayfin login` again to rule out an expired session. In a pipeline, check the service principal's workspace role and the tenant setting for service principals, and grant Contributor on the production workspace.
1. **Authentication layer.** The browser blocked the popup because sign-in doesn't run directly from a click handler. Move the `ensureSignedInWithFabric()` call into a synchronous click handler. If the error were `INVALID_CALLBACK_URL` instead, you would check `allowedRedirectUris` and add only origins you control.
1. **Schema layer.** Run `npx rayfin up status`, and check the entity's `@text()` fields for a missing `max`. Add bounds, review the proposed operations, and apply the schema again.
1. **Secrets layer.** The app isn't deployed to the target, or your signed-in account lacks access to the target workspace. Run `npx rayfin up` for production, sign in with an account that has access, and set the secret again, because secret values don't travel with the app.

## Decide whether to release

You're reviewing a proposed production release. Use only the evidence listed here.

| Evidence source | What it shows |
|:----------------|:--------------|
| Deployment | The development deployment is healthy. The production workflow's `force` input is set to true for this run, and its dry run resolves to the development workspace ID. |
| Sharing | The inventory connector uses delegated access. Two store managers who must receive the app lack access to the warehouse that the connector reads. |
| Monitoring | In App Metrics for the development app, sign-ins are normal, but the query error rate rose after the last schema change. |

Based on this evidence, would you release the app or stop the release? Explain your decision, which problems you would fix first, and what evidence you would gather before you proceed.

The correct decision is to stop. The workflow targets the wrong workspace, `force` is enabled without a reviewed destructive change, two recipients lack access to a delegated source, and the rising error rate suggests a schema problem. Fix the target, turn off `force`, and investigate the error rate at the schema layer first. Then grant the two recipients access to the warehouse, or plan to switch the connector's identity. Gather a clean dry run that names the production workspace, a healthy deployment status, a normal query error rate, and a successful read for a recipient before you release.

## Summary

In this exercise, you deployed a Fabric app to development and production workspaces, previewed the production deployment, and verified the active target. You built a protected GitHub Actions workflow that signs in with a service principal, reviewed how sharing grants access, and used App Metrics and layered diagnosis to decide whether to release.

You have successfully completed this exercise.

## Clean up

If you've finished exploring, delete the resources that you created in this exercise to avoid incurring unnecessary costs and leaving credentials behind.

1. In the Fabric portal, open **Adventure Works Dev**, open **Workspace settings**, and delete the workspace. Confirm that you're deleting the practice workspace, not an existing team workspace.
1. Repeat for **Adventure Works Prod**. Deleting these workspaces removes their app items, databases, and data, so don't use this procedure for real production resources.
1. In GitHub, open the **adventure-release-lab** repository, select **Settings**, and delete the repository. Deleting the repository also deletes its environments, secrets, and variables.
1. Delete the app registration and its client secret.

    ```bash
    az ad app delete --id "$(az ad app list --display-name adventure-release-lab-deploy --query '[0].appId' --output tsv)"
    ```

1. Remove the local **adventure-release-lab** folder and the **mslearn-fabric-apps** folder that you cloned.
