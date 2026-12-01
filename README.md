# iris-api-keys

API authorization for IRIS-to-IRIS integrations, packaged as an IPM module.

- **Issuer** (`ApiKeys.Issuer`) — the system that receives API calls. It issues opaque bearer tokens (`<prefix>_<40 hex>`) with scopes and an expiry date, stores only their SHA-256 hash, supports revocation, and checks `Authorization: Bearer` and the required scope in a REST controller. Scopes are declared in code; a REST class that lacks a scope check does not compile.
- **Outbound** (`ApiKeys.Outbound`) — the system that makes API calls. It stores tokens issued to it by other systems encrypted (AES-256-CBC + HMAC-SHA256) with a master key that lives outside the database, in an environment variable, and adds the token to an outgoing `%Net.HttpRequest`.

Both packages are always installed; the part you don't use stays as empty tables and classes nobody refers to.

The module is meant for system-to-system integrations only. It does not distinguish between services and users, and it has no UI: the admin front end for issuing tokens is built by each application on top of the module's REST endpoints.

> Work in progress: the module is under development, and this README will be completed along with it.

## Installation

```
zpm "install iris-api-keys"
```

## What gets installed

```
Classes
├── ApiKeys.Issuer.*                  receiving side
│   ├── Client, Token, Event          persistent: API clients, their tokens, audit log
│   ├── ScopeRegistry                 base class for the application's scope registry
│   ├── Service                       operations on clients and tokens
│   ├── Auth                          checks the bearer token and scope of a request
│   ├── Scoped, REST                  scope declaration for REST classes, ready-made REST base class
│   └── Admin                         REST endpoints for an admin front end
└── ApiKeys.Outbound.*                calling side
    ├── Credential                    persistent: encrypted tokens for outgoing requests
    └── Cipher                        encryption with the master key

Include
└── ApiKeys.inc                       $$$ApiKeysToken, $$$RequireScope

SQL tables
├── ApiKeys_Issuer.Client, ApiKeys_Issuer.Token, ApiKeys_Issuer.Event
└── ApiKeys_Outbound.Credential

Globals
├── ^ApiKeys.Issuer.*, ^ApiKeys.Outbound.*    table data and indices
├── ^ApiKeys.Config                           settings, set by the application
└── ^ApiKeys.DenyCount                        daily counter that limits denial entries in the audit log
```

All globals start with `ApiKeys.`, so a single global mapping covers the module's data.

The module creates no web applications: the application creates its own and plugs the module in:

- `Include ApiKeys` in classes that use the macros;
- a subclass of `ApiKeys.Issuer.ScopeRegistry` that declares the application's scopes;
- an API class that extends `ApiKeys.Issuer.REST`, or adds `ApiKeys.Issuer.Scoped` to its own REST base class;
- optionally, a subclass of `ApiKeys.Issuer.Admin` for the admin endpoints.

## Settings

Settings are stored in the `^ApiKeys.Config` global and set by the application, usually in its installer:

```objectscript
set ^ApiKeys.Config("Prefix") = "acme"
```

| Key | Default | Purpose |
|---|---|---|
| `Prefix` | — (required for issuer) | prefix of issued tokens, e.g. `acme` → `acme_…`; helps recognize tokens in logs and secret scanning |
| `MaxTokensPerClient` | 10 | maximum number of active tokens per client |
| `MaxDays` | 365 | maximum token lifetime, in days |
| `AllowNoExpiry` | 0 | allow tokens that never expire |
| `KeyEnv` | `APIKEYS_MASTER_KEY` | name of the environment variable holding the outbound master key |

## License

[Apache License 2.0](LICENSE)
