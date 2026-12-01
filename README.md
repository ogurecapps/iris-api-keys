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

## Admin endpoints

`ApiKeys.Issuer.Admin` is a set of REST endpoints for managing clients and tokens. The module does not know how the application's users and roles work, so access is decided by one method, `Actor()`. It returns the id of the current admin, which is written to `CreatedBy`, `RevokedBy` and the audit log, or `""` when access is denied. In `Admin` itself it always returns `""`, so the endpoints stay closed until the application subclasses the class.

### 1. Install the module and set the token prefix

```
zpm "install iris-api-keys"
```

```objectscript
set ^ApiKeys.Config("Prefix") = "acme"
```

### 2. Declare the scopes

Tokens can only be issued with scopes from the registry:

```objectscript
Class Acme.ApiScopes Extends ApiKeys.Issuer.ScopeRegistry
{

XData Scopes [ MimeType = application/json ]
{
{
    "orders:read": "Read orders",
    "orders:write": "Create and update orders"
}
}

}
```

### 3. Subclass `Admin` and implement `Actor()`

Return the admin's id when the current user may manage API keys. For example, if the application's admins hold an IRIS resource:

```objectscript
Class Acme.ApiKeysAdmin Extends ApiKeys.Issuer.Admin
{

ClassMethod Actor() As %String
{
    return:$system.Security.Check("Acme_ApiKeysAdmin", "USE") $username
    return ""
}

}
```

If the application keeps its own users and sessions, use its check instead and return its user id.

### 4. Plug the subclass in

Choose one of two options.

**a. Inside the application's own REST class.** Add a `Map` to the `UrlMap` of the dispatch class of the web application the admin UI already uses:

```xml
<Map Prefix="/api-keys" Forward="Acme.ApiKeysAdmin"/>
```

With the web application at `/api`, the endpoints answer at `/api/api-keys/...`, for example `/api/api-keys/scopes`. A request first passes the `OnPreDispatch` of the application's class, with its session and authentication, and then `Actor()` decides whether this user is an admin.

- Do not make the application's REST class a subclass of `ApiKeys.Issuer.Admin`. A subclass's `UrlMap` replaces the parent's, so the endpoints would disappear, and `Actor()` would close the whole API.
- Mount the endpoints in the class used by the admin UI, not in the integration API that extends `ApiKeys.Issuer.REST`. Otherwise every admin request would need a bearer token with that API's scope.
- `Map` and `Route` entries are matched in order: put the `Map` before routes whose URL could also match `/api-keys/...`.

**b. As a separate web application.** Create a web application whose dispatch class is the subclass, with authentication that sets `$username` (for example, password):

```objectscript
zn "%SYS"
set props("NameSpace") = "ACME"
set props("DispatchClass") = "Acme.ApiKeysAdmin"
set props("AutheEnabled") = 32
do ##class(Security.Applications).Create("/acme/api-keys", .props)
```

The endpoints then answer at `/acme/api-keys/...`.

### Endpoints

| Method | URL | Body | Response |
|---|---|---|---|
| GET | `/scopes` | | `{"scope": "description"}` |
| GET | `/clients` | | clients |
| POST | `/clients` | `{"name", "contact"}` | the new client |
| PUT | `/clients/:id` | `{"contact", "disabled"}`, a missing field is left as is | the client |
| GET | `/clients/:id/tokens` | | the client's tokens, without the tokens themselves |
| POST | `/clients/:id/tokens` | `{"name", "scopes": [], "expiresInDays"}` | `{"id", "token", "expiresAt"}` |
| DELETE | `/tokens/:id` | | the revoked token; it stays in the list |
| GET | `/clients/:id/events` | | the client's audit log |

- The token itself is returned only once, in the response to `POST /clients/:id/tokens`; the database keeps only its hash. Show it to the admin with a note to copy it now.
- Clients and tokens are never deleted: clients are disabled, tokens are revoked.
- Dates are ISO 8601 in UTC (`2026-11-30T12:00:00Z`); a missing date is `""`.
- Errors return `{"error": "..."}` with status `400` (invalid request or a rule such as an unknown scope or the active token limit), `403` (`Actor()` returned `""`) or `404` (unknown client or token).

## License

[Apache License 2.0](LICENSE)
