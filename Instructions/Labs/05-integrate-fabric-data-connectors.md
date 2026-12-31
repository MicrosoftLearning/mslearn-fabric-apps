---
lab:
    title: 'Integrate Fabric data using connectors'
    description: 'Connect a Fabric app to a warehouse and a semantic model, choose the identity for each connector, and build and deploy an inventory view and a sales view.'
    level: 300
    duration: 38
    islab: true
    primarytopics:
        - Microsoft Fabric
        - Fabric Apps
---

# Integrate Fabric data using connectors

In this lab, you connect a Fabric app to data that already exists in Microsoft Fabric. You create a sample warehouse with inventory and sales tables, build a semantic model on the sales table, and then use the Rayfin CLI to add a connector for each source. The warehouse connector runs as the app, and the semantic model connector runs as the signed-in user.

In this lab, you:

- Create a sample warehouse and a semantic model with a DAX measure
- Search for, add, inspect, and invoke connectors with explicit identities
- Define a typed entity connector for a warehouse table and wire both connectors into the client
- Build and deploy an inventory view and a sales view
- Optionally predict what a new app recipient sees under each identity mode

This lab takes approximately **38** minutes to complete. The optional challenge isn't included in that estimate. The lab is self-contained: you create all the data, the app project, and the Fabric items that it needs.

> **Note**: Some of the technologies used in this lab are in preview or in active development. You might experience some unexpected behavior, warnings, or errors.

## Prerequisites

To complete this lab, you need:

- A Fabric workspace on a trial or paid capacity where Fabric Apps is enabled, and where you have the Contributor or Admin role. You create a warehouse, a semantic model, and an app item in this workspace.
- The **Semantic Model Execute Queries REST API** tenant setting enabled by an administrator. Your account also needs Read and Build permissions on the semantic model. You get both permissions on the model that you create in this lab.
- [Node.js 24](https://nodejs.org/) installed locally.
- [Git](https://git-scm.com/downloads) installed locally, or a browser to download the lab files as a ZIP file.
- A code editor such as [Visual Studio Code](https://code.visualstudio.com/).
- Working knowledge of TypeScript and React, and the ability to read basic SQL and DAX queries.

## Create the sample warehouse

The lab uses two tables in one warehouse: inventory for the warehouse connector and sales for the semantic model connector. The script that creates them is in the lab repository.

1. Get the lab files by cloning the repository, or download it as a ZIP file from `https://github.com/MicrosoftLearning/mslearn-fabric-apps` and extract it.

    ```bash
    git clone https://github.com/MicrosoftLearning/mslearn-fabric-apps.git
    ```

1. In the Fabric portal, open your development workspace. Select **New item**, search for **Warehouse**, and create a warehouse named `AdventureWorksConnectors`.
1. Open the warehouse and select **New SQL query**.
1. Open `Labfiles/05-integrate-fabric-data-connectors/create-warehouse-tables.sql` from the lab files, paste its contents into the query editor, and select **Run**. Run the script once.
1. Confirm that the query results contain five inventory rows and six sales rows. If the tables don't appear in the warehouse explorer, refresh it.

The script declares a primary key on `ProductInventory` for metadata discovery. Fabric Warehouse doesn't enforce uniqueness, so the sample supplies unique product IDs. For details, see [Warehouse table constraints](/fabric/data-warehouse/table-constraints).

## Create the sales semantic model

The semantic model is a separate Fabric item backed by the warehouse's `Sales` table. A new warehouse doesn't create a semantic model automatically.

1. In the warehouse ribbon, select **New semantic model**.

    ![Screenshot of the AdventureWorksConnectors warehouse ribbon with the New semantic model button highlighted.](../media/05-semantic-model-new.png)

1. In the **New semantic model** dialog, enter `AdventureWorksSales`, choose your development workspace, and select **Direct Lake on SQL**. Expand **dbo**, select only the **Sales** table, and select **Confirm**.

    ![Screenshot of the New semantic model dialog with AdventureWorksSales entered, Direct Lake on SQL selected, and only the Sales table checked.](../media/05-semantic-model-dialog.png)

1. Open the new semantic model and select **Open data model**. Confirm that the table is named `Sales` and contains `SaleID`, `Region`, and `Amount`.
1. Select the **Sales** table, select **New measure**, and enter the following definition:

    ```dax
    Total Sales = SUM('Sales'[Amount])
    ```

    ![Screenshot of the AdventureWorksSales model with New measure highlighted, the Total Sales formula summing Amount, and the measure listed under Sales.](../media/05-semantic-mode-measure.png)

1. Confirm that **Total Sales** appears under **Sales** and that the model changes are saved.

The measure sums `Amount` under the current filter context. The sales view that you build later groups it by `Region`, producing totals of 2,000 for North, 1,600 for South, and 2,000 for West. For the current creation workflow, see [Create a Power BI semantic model](/fabric/data-warehouse/create-semantic-model).

## Create the app project

Now create a Fabric Apps project and add the connectors capability pack, which adds the frontend connector SDK and the client wiring.

1. In a terminal, go to the folder where you want to create the project. Create the project, and accept the default `blankapp` template when prompted.

    ```bash
    npm create @microsoft/rayfin@latest -- adventure-connectors --workspace <workspace-name>
    cd adventure-connectors
    ```

1. If the CLI asks you to sign in, run `npx rayfin login` and follow the prompts.
1. In the project root, add the `connectors` capability pack.

    ```bash
    npm run pack:add -- connectors
    ```

## Find and add the connectors

The connector commands follow three steps: `search` finds a source, `add` declares it in `rayfin/rayfin.yml`, and `inspect` and `invoke` verify access from the command line.

1. Search for the warehouse.

    ```bash
    npx rayfin connector search --all-workspaces --type fabric-warehouse --json
    ```

    Example output follows. The GUIDs are replaced with placeholders. Use the actual IDs from your own output.

    ```json
    {
        "status": "ok",
        "query": "",
        "scope": {
            "allWorkspaces": true
        },
        "count": 1,
        "sources": [
            {
                "connectorType": "fabric-warehouse",
                "itemType": "Warehouse",
                "workspaceId": "<workspace-id>",
                "workspaceName": "LabWorkspace",
                "itemId": "<warehouse-item-id>",
                "displayName": "AdventureWorksConnectors",
                "capabilities": {
                    "operations": [
                        "read"
                    ],
                    "defaultAuth": "application",
                    "requiresVersion": false
                },
                "suggestedName": "adventureworksconnectors",
                "addCommand": "rayfin connector add --type fabric-warehouse --workspace-id <workspace-id> --item-id <warehouse-item-id> --name adventureworksconnectors"
            }
        ]
    }
    ```

1. Search for the semantic model.

    ```bash
    npx rayfin connector search --all-workspaces --type fabric-semanticmodel --json
    ```

    The result has the same structure. For `AdventureWorksSales`, `connectorType` is `fabric-semanticmodel`, `operations` lists `executeQuery`, `defaultAuth` is `delegated`, and `requiresVersion` is `true`.

1. Note the `workspaceId` and the `itemId` of each result. Use them for `<workspace-id>`, `<warehouse-item-id>`, and `<model-item-id>` in the next steps. Don't run the returned `addCommand` unchanged: the following commands set the connector names, identities, and operations that this lab requires.
1. Add the warehouse with application access and read-only operations. Every user sees the same shared inventory data, so application access fits.

    ```bash
    npx rayfin connector add --type fabric-warehouse --workspace-id <workspace-id> --item-id <warehouse-item-id> --name adventureworksconnectors --operations read --auth application
    ```

1. Add the semantic model with delegated access, which is its only option. Each manager sees sales figures under their own permissions.

    ```bash
    npx rayfin connector add --type fabric-semanticmodel --workspace-id <workspace-id> --item-id <model-item-id> --name adventureworkssales --auth delegated
    ```

1. Each command prints a version-pinned `npm install` command. Run each printed command exactly as shown, and don't drop the version. An unpinned install can leave two Rayfin version lines in one app.
1. Open `rayfin/rayfin.yml`. Under `connectors:`, confirm each entry's `auth.type` and `operations` list. The warehouse lists only `read`, and the semantic model lists `executeQuery`.

> **Tip**: `connector add` writes the type's default identity. Re-adding an existing connector resets `auth.type` to the default unless you pass `--auth` again, so always check `auth.type` in `rayfin.yml`.

## Verify the connectors

Before you build a user interface, prove that both connectors return data. These commands run under your developer identity.

1. Inspect the warehouse. The first command lists tables and views, and the second samples one table.

    ```bash
    npx rayfin connector inspect --name adventureworksconnectors
    npx rayfin connector inspect --name adventureworksconnectors --entity dbo.ProductInventory --rows 5
    ```

    The first command lists the `dbo` tables `ProductInventory` and `Sales` as `BASE TABLE`, followed by system views in the `queryinsights` and `sys` schemas. The second command returns the five sample inventory records. Query timings can vary.

    ```text
    Inspect result for connector:adventureworksconnectors
    connector type: fabric-warehouse
    rows: 5
    query mode: structured
    entity: dbo.ProductInventory
    Columns: ProductID (integer), productName (text), warehouseLocation (text), quantityOnHand (integer)
    | ProductID | productName   | warehouseLocation | quantityOnHand |
    |-----------|---------------|-------------------|----------------|
    | 1         | Road bike     | Seattle           | 12             |
    | 2         | Mountain bike | Portland          | 8              |
    | 3         | Touring bike  | Seattle           | 25             |
    | 4         | Helmet        | Portland          | 40             |
    | 5         | Brake lever   | Seattle           | 6              |
    ```

1. Inspect the semantic model's `Sales` table.

    ```bash
    npx rayfin connector inspect --name adventureworkssales --entity Sales --rows 5
    ```

    The sample has six sales records, but `--rows 5` limits this inspection to five, as indicated by `truncated to cap`.

    ```text
    Inspect result for connector:adventureworkssales
    connector type: fabric-semanticmodel
    rows: 5 (truncated to cap)
    query mode: structured
    entity: Sales
    Columns: Sales[SaleID] (unknown), Sales[Region] (unknown), Sales[Amount] (unknown)
    | Sales[SaleID] | Sales[Region] | Sales[Amount] |
    |---------------|---------------|---------------|
    | 1             | North         | 1200          |
    | 2             | North         | 800           |
    | 3             | South         | 950           |
    | 4             | South         | 650           |
    | 5             | West          | 1500          |
    ```

1. Create the folder `rayfin/queries` if it doesn't exist. Then create the file `rayfin/queries/top-sales.json` with a DAX query payload. Keeping the payload in a file prevents shell quoting from changing the DAX.

    ```json
    {
      "query": "EVALUATE TOPN(5, 'Sales')",
      "resultSetRowCountLimit": 500
    }
    ```

1. Invoke the semantic model connector with the payload file.

    ```bash
    npx rayfin connector invoke adventureworkssales executeQuery --file rayfin/queries/top-sales.json
    ```

    If the CLI prompts you to consent to Power BI access, complete the prompt. Signing in with `rayfin login` consents to the Fabric scope, and the direct semantic model path also needs the Power BI scope.

> **Note**: The CLI commands ran under your developer identity, so they prove that you can reach the sources. They don't prove what the deployed connectors can do. The warehouse connector runs as the app identity and the semantic model connector runs as each signed-in user, so you test both in the deployed app at the end of this lab.

## Define the inventory entity

For tabular sources, `connector add` writes the `connectors:` entry in `rayfin.yml`, scaffolds `rayfin/connectors/<name>/schema.ts`, and runs schema discovery that writes `metadata.json`. It doesn't write entity `.ts` files. You write one entity file for each table that the app needs, using `metadata.json` as the only source of truth.

1. Open `rayfin/connectors/adventureworksconnectors/` and find `schema.ts` and `metadata.json`. The folder follows the connector name in `rayfin.yml`, not the source's table name.
1. In `metadata.json`, find `ProductInventory` under the `dbo` schema. Confirm that `primaryKeyColumns` contains `ProductID`, `productName` has `maxLength: 100`, and `warehouseLocation` has `maxLength: 50`.
1. Create `rayfin/connectors/adventureworksconnectors/ProductInventory.ts` with the following code. Keep relative imports in `rayfin/` ending in `.js`.

    ```typescript
    import { authenticated, entity, int, text } from '@microsoft/rayfin-core';
    import { Source } from '@microsoft/rayfin-connectors';

    @authenticated(['read'])
    @entity()
    export class ProductInventory extends Source({
      schema: 'dbo',
      table: 'ProductInventory',
      primaryKey: ['productId'],
    }) {
      @int({ column: 'ProductID' }) productId!: number;
      @text({ max: 100 }) productName!: string;
      @text({ max: 50 }) warehouseLocation!: string;
      @int() quantityOnHand!: number;
    }
    ```

    The entity class extends `Source({...})`, which names the schema, table, and primary key. Each property uses a field decorator that matches the SQL type, and `column` maps a property to a column whose name differs. The metadata names the SQL key `ProductID`, so the entity maps it to the property `productId`, and `primaryKey` uses `productId`. The `max` values come from each column's `maxLength`. If your table has no key metadata, omit `primaryKey` rather than guessing one.

    `@authenticated(['read'])` grants read access to signed-in users, within the source permissions of the configured identity. The entity role and the connector's operations both allow only `read`.

1. Replace the contents of `rayfin/connectors/adventureworksconnectors/schema.ts` with the following code. It exports the entity, the connector schema type, and the `connectorConfig` value.

    ```typescript
    import type { GraphQLBackedConnector } from '@microsoft/rayfin-connector-fabric-graphql';
    import type { ConnectorConfig } from '@microsoft/rayfin-connectors';
    import type { ProductInventory } from './ProductInventory.js';

    export type { ProductInventory } from './ProductInventory.js';

    export const connectorConfig = {
      connector: 'fabric-warehouse',
      operations: ['read'],
      entities: {
        ProductInventory: ['productId', 'productName', 'warehouseLocation', 'quantityOnHand'],
      },
    } as const satisfies ConnectorConfig;

    export type InventorySchema = GraphQLBackedConnector<
      { ProductInventory: typeof ProductInventory },
      typeof connectorConfig
    >;
    ```

    Use entity property names in `entities`, not SQL column names. Prefer string arrays unless the app selects relationship paths.

The entity definition follows these rules:

- `metadata.json` decides primary keys and relationships. Don't infer a primary key from a column name, and don't edit `metadata.json`. To refresh it, re-add the connector with the intended name, operations, and identity flags.
- TypeScript types describe the shape of data and don't decide who can see it. Limit access by combining read-only `operations`, entity roles such as `@authenticated`, `@anonymous`, or `@role` whose actions are a subset of the connector's `operations`, and, with delegated access, row policies that compare `claims` to a column. With application access, `claims` doesn't distinguish users in the source query.

## Wire the connectors into the client

Each connector is available as `client.connectors.<name>`. The key matches the name in `rayfin/rayfin.yml`, the schema type, and the configuration map. The semantic model also needs a client-side runtime; the warehouse doesn't.

1. Open `packages/frontend/src/lib/connectors.ts`. It already wires `adventureworkssales`. The warehouse isn't wired because its schema didn't export `connectorConfig` when you added it.
1. Take ownership of this file as described in its header: remove the `@generated by` banner line. Keep any copyright header, and replace the imports and exports with the following code. The CLI no longer overwrites this file after you remove the banner, so you maintain these entries yourself.

    ```typescript
    import type {
      ConnectorConfigs,
      ConnectorsRuntime,
    } from '@microsoft/rayfin-connectors';
    import { fabricSemanticModel } from '@microsoft/rayfin-connector-fabric-semanticmodel';
    import {
      connectorConfig as inventoryConfig,
      type InventorySchema,
    } from '../../../../rayfin/connectors/adventureworksconnectors/schema';
    import {
      connectorConfig as salesConfig,
      type AdventureworkssalesSchema,
    } from '../../../../rayfin/connectors/adventureworkssales/schema';

    export type AppConnectorsSchema = {
      adventureworksconnectors: InventorySchema;
      adventureworkssales: AdventureworkssalesSchema;
    };

    export const connectorConfigs = {
      adventureworksconnectors: inventoryConfig,
      adventureworkssales: salesConfig,
    } satisfies ConnectorConfigs<AppConnectorsSchema>;

    export const connectorRuntimes: ConnectorsRuntime = {
      adventureworkssales: fabricSemanticModel(),
    };
    ```

    `fabricSemanticModel()` decodes the semantic model's query response. Its key in `connectorRuntimes` matches the connector name.

1. Open `packages/frontend/src/lib/rayfin-client.ts`. Confirm that `RayfinClient.create` registers the connectors service using these maps. Leave the existing authentication and configuration resolution unchanged.

    ```typescript
    connectors: connectorsService<AppConnectorsSchema>({
      configs: connectorConfigs,
      runtime: connectorRuntimes,
    }),
    ```

1. Run `npx rayfin connector list`. It reads the local configuration without calling Fabric. Confirm that both connectors appear.

## Query sales by region

A semantic model connector exposes the function-style operation `executeQuery`, which accepts DAX and returns a result set. The app uses measures defined in the model rather than rebuilding their calculations in TypeScript. A DAX query starts with `EVALUATE`, which returns a table. In the following query, `SUMMARIZECOLUMNS` groups by `Sales[Region]` and evaluates `[Total Sales]` for each region. The quoted alias `"Total Sales"` names the result column, and `[Total Sales]` refers to the measure that you defined in the model.

1. Create `rayfin/queries/sales-by-region.dax` with the following query. Use the table, column, and measure names from the model.

    ```dax
    EVALUATE
    SUMMARIZECOLUMNS(
      'Sales'[Region],
      "Total Sales", [Total Sales]
    )
    ```

1. Verify the query from the project root:

    ```bash
    npx rayfin connector inspect --name adventureworkssales --query rayfin/queries/sales-by-region.dax
    ```

    Example output follows. Query timings and row order can vary because the DAX query doesn't specify an `ORDER BY` clause.

    ```text
    Inspect result for connector:adventureworkssales
    connector type: fabric-semanticmodel
    rows: 3
    query mode: raw
    Columns: Sales[Region] (unknown), [Total Sales] (unknown)
    | Sales[Region] | [Total Sales] |
    |---------------|---------------|
    | West          | 2000          |
    | North         | 2000          |
    | South         | 1600          |
    ```

The `executeQuery` operation returns a status and either a table or an error:

- **Success:** `result.table.columns` describes the columns, and each entry in `result.table.rows` is an array whose values follow the same column order. The sales view pairs names and values before reading `Sales[Region]` and `[Total Sales]`.
- **Failure:** `result.error` has a message and a category: `network`, `api`, `query`, `overflow`, or `unknown`. An `api` error can indicate a permission, authentication, or throttling problem. The app displays the error rather than substituting mock data.
- **Limits:** `resultSetRowCountLimit` bounds the response. If the result exceeds the limit, the connector returns an `overflow` error rather than a table that appears complete. A call waits up to five minutes by default, and an optional second argument such as `{ timeoutMs: 30000 }` sets a shorter timeout.

Keep DAX inputs controlled, and don't construct DAX from unvalidated user input.

## Build the inventory and sales views

Queries on a warehouse entity use the same chain as the data client, with one difference. A chain that uses `where`, `orderBy`, or `first` needs an explicit `select([...])`, or it throws `SELECTION_REQUIRED`.

1. Create `packages/frontend/src/InventoryView.tsx` with the following code. It uses the template's `getRayfinClient()` function and reads the fields needed for the view.

    ```tsx
    import { useEffect, useState } from 'react';
    import { getRayfinClient } from './lib/rayfin-client';

    type Row = {
      productId: number;
      productName: string;
      quantityOnHand: number;
    };

    export function InventoryView() {
      const [rows, setRows] = useState<Row[]>([]);
      const [error, setError] = useState('');

      useEffect(() => {
        async function loadInventory() {
          try {
            const client = await getRayfinClient();
            const result = await client.connectors.adventureworksconnectors.ProductInventory
              .select(['productId', 'productName', 'quantityOnHand'])
              .orderBy({ quantityOnHand: 'asc' })
              .first(20)
              .execute();
            setRows(result as Row[]);
          } catch (error) {
            setError(error instanceof Error ? error.message : 'Query failed.');
          }
        }
        loadInventory();
      }, []);

      return (
        <section className="p-400 text-foreground">
          <h2 className="mb-400 text-600 font-semibold">Lowest stock</h2>
          {error && <p role="alert" className="mb-400 text-destructive">{error}</p>}
          <div className="overflow-x-auto">
            <table className="w-full max-w-xl text-300">
              <thead className="bg-muted">
                <tr>
                  <th scope="col" className="px-400 py-300 text-left font-semibold">
                    Product
                  </th>
                  <th scope="col" className="px-400 py-300 text-right font-semibold">
                    Quantity on hand
                  </th>
                </tr>
              </thead>
              <tbody>
                {rows.map((row) => (
                  <tr key={row.productId} className="border-b border-border hover:bg-accent">
                    <td className="px-400 py-300">{row.productName}</td>
                    <td className="px-400 py-300 text-right tabular-nums">
                      {row.quantityOnHand}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      );
    }
    ```

1. Create `packages/frontend/src/SalesView.tsx` with the following code. It checks the result status and displays loading, empty, and error states.

    ```tsx
    import { useEffect, useState } from 'react';
    import { getRayfinClient } from './lib/rayfin-client';

    type SalesRow = { region: string; totalSales: number };

    const salesByRegion = `EVALUATE
    SUMMARIZECOLUMNS(
      'Sales'[Region],
      "Total Sales", [Total Sales]
    )`;

    export function SalesView() {
      const [rows, setRows] = useState<SalesRow[]>([]);
      const [error, setError] = useState('');
      const [loading, setLoading] = useState(true);

      useEffect(() => {
        async function loadSales() {
          try {
            const client = await getRayfinClient();
            const result = await client.connectors.adventureworkssales.executeQuery({
              query: salesByRegion,
              resultSetRowCountLimit: 500,
            });
            if (result.status !== 'success') {
              setError(`${result.error.category}: ${result.error.message}`);
              return;
            }
            setRows(
              result.table.rows.map((row) => {
                const record = Object.fromEntries(
                  result.table.columns.map((column, index) => [column.name, row[index]]),
                );
                return {
                  region: String(record['Sales[Region]'] ?? ''),
                  totalSales: Number(record['[Total Sales]'] ?? 0),
                };
              }),
            );
          } catch (error) {
            setError(error instanceof Error ? error.message : 'Query failed.');
          } finally {
            setLoading(false);
          }
        }
        loadSales();
      }, []);

      return (
        <section className="p-400 text-foreground">
          <h2 className="mb-400 text-600 font-semibold">Sales by region</h2>
          {loading && <p role="status">Loading sales...</p>}
          {error && <p role="alert" className="mb-400 text-destructive">{error}</p>}
          {!loading && !error && rows.length === 0 && <p>No sales results.</p>}
          {rows.length > 0 && (
            <div className="overflow-x-auto">
              <table className="w-full max-w-xl text-300">
                <thead className="bg-muted">
                  <tr>
                    <th scope="col" className="px-400 py-300 text-left font-semibold">
                      Region
                    </th>
                    <th scope="col" className="px-400 py-300 text-right font-semibold">
                      Total sales
                    </th>
                  </tr>
                </thead>
                <tbody>
                  {rows.map((row) => (
                    <tr key={row.region} className="border-b border-border hover:bg-accent">
                      <td className="px-400 py-300">{row.region}</td>
                      <td className="px-400 py-300 text-right tabular-nums">
                        {row.totalSales.toLocaleString()}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </section>
      );
    }
    ```

1. In `packages/frontend/src/App.tsx`, replace the starting view's import and the `App` component with the following code. Keep any file header and the default export. Leave the template's authentication setup unchanged.

    ```tsx
    import { InventoryView } from './InventoryView';
    import { SalesView } from './SalesView';

    function App() {
      return (
        <>
          <InventoryView />
          <SalesView />
        </>
      );
    }

    export default App;
    ```

## Deploy and verify the app

`rayfin dev` reads the `connectors:` block but doesn't wire it, so connector calls need a deployed app. The same frontend shows inventory through application access and sales through delegated access, because each connector declares its own identity mode.

1. From the project root, preview the deployment and then deploy. Resolve any build or type errors before testing the app. A missing `adventureworksconnectors` property usually means the connector name differs between the configuration and client maps.

    ```bash
    npx rayfin up --dry-run
    npx rayfin up
    npx rayfin up status
    ```

1. Open the deployed app URL and sign in. Confirm that the inventory view shows the five sample products, ordered by quantity from lowest to highest: Brake lever, Mountain bike, Road bike, Touring bike, and Helmet. Confirm that the sales view shows three regions with totals of 2,000 for North, 1,600 for South, and 2,000 for West.
1. Confirm the identity of each connector. `adventureworksconnectors` must use `application`, and `adventureworkssales` must use `delegated`.

    ```bash
    npx rayfin connector list --json
    ```

## Challenge (optional)

Adventure Works shares the app with a new regional manager. The manager can run the app and has no access to the warehouse or the semantic model. A one-user test can't prove another user's access, so predict and justify before you verify.

App access and data access aren't the same. The sharing experience reviews the app's lineage and presents related items according to the identity mode of each connector:

| Identity mode | What sharing presents | Who needs source access |
|:--------------|:----------------------|:------------------------|
| Application | Items accessed with application authentication aren't presented for per-user grants. | The app identity needs source permissions. Users don't need their own grants to those items. |
| Delegated | Related items accessed on behalf of the signed-in user are presented for review. | Each user needs access and the permissions that the operation requires. |

1. For each connector, write a one-sentence prediction: what does the new manager see in the inventory view, and what do they see in the sales view?
1. Justify each prediction by using the connector's `auth.type`, the identity that runs the query, and the sharing rules. If you need a hint, remember that the application identity is the app item owner, and a delegated call runs as the signed-in user.
1. Verify what you can without a second user. Run `npx rayfin connector list`, check each `auth.type` and `operations` list in `rayfin/rayfin.yml`, and confirm that the inventory connector allows only `read`.
1. Decide which change fixes the sales view for this manager, and explain why that change is a governance decision and not a configuration shortcut.

Compare your answers with the expected reasoning:

- The inventory view returns the same rows for the new manager, because the query runs as the app identity. The manager needs only app access and the `read` entity role.
- The sales view shows an error for the new manager, because the delegated call runs under the manager's identity, and the manager lacks access to the model. Sharing the app doesn't grant access to related items that you leave unshared.
- Granting the manager Read and Build on the semantic model, or sharing the model in the sharing experience, fixes the sales view and keeps per-user governance. Switching the sales connector to `application` isn't possible, because semantic models support delegated access only.

## Summary

In this lab, you created a sample warehouse and a semantic model, added a connector for each with an explicit identity, and verified both from the command line. You defined a typed entity for the warehouse table, wired both connectors into the client, built an inventory view and a sales view, and verified them in a deployed app.

You have successfully completed this lab.

## Clean up

If you've finished exploring, delete the resources that you created in this lab. Deleting the app doesn't delete the warehouse or the semantic model that its connectors access.

1. Stop any running local development session and close terminals or editor windows that use the project.
1. In your development Fabric workspace, delete the `adventure-connectors` app item and any remaining child items created for the app. The entity roles and connector configuration that you added are part of the app and are removed with it.
1. Delete the `AdventureWorksSales` semantic model and the `AdventureWorksConnectors` warehouse. Deleting the warehouse removes the sample tables and rows.
1. If you shared the app or granted permissions during the challenge, remove those grants.
1. Delete the local `adventure-connectors` project folder, and optionally the cloned or extracted lab files folder.
