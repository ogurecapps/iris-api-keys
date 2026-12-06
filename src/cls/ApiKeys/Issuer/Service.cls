/// Operations on clients and tokens, used by the admin endpoints and from the terminal
/// (actor is whoever performs the action: the admin's id in the application, or $username)
Class ApiKeys.Issuer.Service
{

Parameter TOKENBYTES = 20;

ClassMethod Hash(token As %String) As %String [ CodeMode = expression ]
{
..Hex($SYSTEM.Encryption.SHAHash(256, token))
}

ClassMethod Hex(bytes As %Binary) As %String [ CodeMode = expression, Private ]
{
$ZCONVERT(##class(%xsd.hexBinary).LogicalToXSD(bytes), "L")
}

ClassMethod CreateClient(
	name As %String,
	contact As %String,
	actor As %String,
	Output client As ApiKeys.Issuer.Client) As %Status
{
	Set client = ##class(ApiKeys.Issuer.Client).%New()
	Set client.Name = name
	Set client.Contact = contact
	Try {
		Tstart
		$$$ThrowOnError(client.%Save())
		$$$ThrowOnError(##class(ApiKeys.Issuer.Event).Log("client", client, , actor, "created"))
		Tcommit
	} Catch ex {
		Trollback 1
		Set client = ""
		Return ex.AsStatus()
	}
	Return $$$OK
}

/// Saves and logs only what has changed
ClassMethod UpdateClient(
	client As ApiKeys.Issuer.Client,
	contact As %String,
	disabled As %Boolean,
	actor As %String) As %Status
{
	Set changes = ""
	Set:contact'=client.Contact changes = changes_$LISTBUILD("contact")
	Set:disabled'=client.Disabled changes = changes_$LISTBUILD($SELECT(disabled: "disabled", 1: "enabled"))
	Return:changes="" $$$OK

	Set client.Contact = contact
	Set client.Disabled = disabled
	Try {
		Tstart
		$$$ThrowOnError(client.%Save())
		$$$ThrowOnError(##class(ApiKeys.Issuer.Event).Log("client", client, , actor, $LISTTOSTRING(changes, ", ")))
		Tcommit
	} Catch ex {
		Trollback 1
		Do client.%Reload()
		Return ex.AsStatus()
	}
	Return $$$OK
}

ClassMethod Issue(
	client As ApiKeys.Issuer.Client,
	name As %String,
	scopes As %List,
	days As %Integer,
	actor As %String,
	Output token As %String,
	Output tok As ApiKeys.Issuer.Token) As %Status
{
	Set (token, tok) = ""
	Set prefix = $GET(^ApiKeys.Config("Prefix"))
	Return:prefix="" $$$ERROR($$$GeneralError, "Token prefix is not configured (setting Prefix)")
	Return:client.Disabled $$$ERROR($$$GeneralError, $$$FormatText("Client '%1' is disabled", client.Name))

	Set sc = ..CheckScopes(scopes)
	Return:$$$ISERR(sc) sc
	Set sc = ..CheckDays(days)
	Return:$$$ISERR(sc) sc

	Set clientId = client.%Id()
	Set now = $ZDATETIME($ZTIMESTAMP, 3)
	&sql(SELECT COUNT(*) INTO :count FROM ApiKeys_Issuer.Token WHERE Client = :clientId AND RevokedAt IS NULL AND (ExpiresAt IS NULL OR ExpiresAt > :now))
	Return:SQLCODE<0 $$$ERROR($$$SQLError, SQLCODE, $GET(%msg))
	Set max = $GET(^ApiKeys.Config("MaxTokensPerClient"), 10)
	Return:count>=max $$$ERROR($$$GeneralError, $$$FormatText("Active token limit reached (%1). Revoke an unused token first", max))

	Set token = prefix_"_"_..Hex($SYSTEM.Encryption.GenCryptRand(..#TOKENBYTES))

	Set tok = ##class(ApiKeys.Issuer.Token).%New()
	Set tok.Client = client
	Set tok.Name = name
	Set tok.Scopes = $LISTTOSTRING(scopes, " ")
	Set tok.TokenHash = ..Hash(token)
	Set tok.Hint = $EXTRACT(token, *-3, *)
	Set tok.CreatedBy = actor
	Set:days>0 tok.ExpiresAt = $SYSTEM.SQL.Functions.DATEADD("dd", days, now)

	Try {
		Tstart
		$$$ThrowOnError(tok.%Save())
		$$$ThrowOnError(##class(ApiKeys.Issuer.Event).Log("issue", client, tok, actor, tok.Scopes))
		Tcommit
	} Catch ex {
		Trollback 1
		Set (token, tok) = ""
		Return ex.AsStatus()
	}
	Return $$$OK
}

ClassMethod Revoke(
	id As %Integer,
	actor As %String) As %Status
{
	Set tok = ##class(ApiKeys.Issuer.Token).%OpenId(id)
	Return:'$ISOBJECT(tok) $$$ERROR($$$GeneralError, "Token not found")
	Return:tok.RevokedAt'="" $$$OK

	Set tok.RevokedAt = $ZDATETIME($ZTIMESTAMP, 3)
	Set tok.RevokedBy = actor
	Try {
		Tstart
		$$$ThrowOnError(tok.%Save())
		$$$ThrowOnError(##class(ApiKeys.Issuer.Event).Log("revoke", tok.Client, tok, actor))
		Tcommit
	} Catch ex {
		Trollback 1
		Return ex.AsStatus()
	}
	Return $$$OK
}

ClassMethod FindActive(
	token As %String,
	Output tok As ApiKeys.Issuer.Token) As %Status
{
	Set tok = ##class(ApiKeys.Issuer.Token).TokenHashIdxOpen(..Hash(token))
	Return:'$ISOBJECT(tok) $$$ERROR($$$GeneralError, "Unknown token")

	If 'tok.IsActive() {
		Do ##class(ApiKeys.Issuer.Event).Deny(tok, "inactive")
		Set tok = ""
		Return $$$ERROR($$$GeneralError, "Token is expired or revoked, or its client is disabled")
	}

	Do tok.Touch()
	Return $$$OK
}

ClassMethod CheckScopes(scopes As %List) As %Status
{
	Return:$LISTLENGTH(scopes)=0 $$$ERROR($$$GeneralError, "At least one scope is required")
	Set known = ##class(ApiKeys.Issuer.ScopeRegistry).All()
	Set ptr = 0
	While $LISTNEXT(scopes, ptr, scope) {
		Return:'known.%IsDefined(scope) $$$ERROR($$$GeneralError, "Unknown scope: "_scope)
	}
	Return $$$OK
}

ClassMethod CheckDays(days As %Integer) As %Status
{
	Set max = $GET(^ApiKeys.Config("MaxDays"), 365)
	Return:days'?1.N $$$ERROR($$$GeneralError, $$$FormatText("Token lifetime must be a whole number of days from 1 to %1", max))
	Return:(+days = 0)&&$GET(^ApiKeys.Config("AllowNoExpiry"), 0) $$$OK
	Return:(days < 1)||(days > max) $$$ERROR($$$GeneralError, $$$FormatText("Token lifetime must be from 1 to %1 days", max))
	Return $$$OK
}

ClassMethod ListClients() As %DynamicArray
{
	Set res = []
	Set rs = ..Query("SELECT ID FROM ApiKeys_Issuer.Client ORDER BY Name")
	While rs.%Next() {
		Do res.%Push(..ClientJSON(##class(ApiKeys.Issuer.Client).%OpenId(rs.ID)))
	}
	Return res
}

ClassMethod ClientJSON(client As ApiKeys.Issuer.Client) As %DynamicObject
{
	Set res = {"id": (+client.%Id()), "name": (client.Name), "contact": (client.Contact), "created": (..ISOTime(client.Created))}
	Do res.%Set("disabled", client.Disabled, "boolean")
	Return res
}

ClassMethod ListTokens(clientId As %Integer) As %DynamicArray
{
	Set res = []
	Set rs = ..Query("SELECT ID FROM ApiKeys_Issuer.Token WHERE Client = ? ORDER BY Created DESC, ID DESC", clientId)
	While rs.%Next() {
		Do res.%Push(..TokenJSON(##class(ApiKeys.Issuer.Token).%OpenId(rs.ID)))
	}
	Return res
}

/// The token hash is never returned
ClassMethod TokenJSON(tok As ApiKeys.Issuer.Token) As %DynamicObject
{
	Set res = {
		"id": (+tok.%Id()),
		"name": (tok.Name),
		"hint": (tok.Hint),
		"scopes": (..ScopesArray(tok.Scopes)),
		"created": (..ISOTime(tok.Created)),
		"createdBy": (tok.CreatedBy),
		"expiresAt": (..ISOTime(tok.ExpiresAt)),
		"revokedAt": (..ISOTime(tok.RevokedAt)),
		"revokedBy": (tok.RevokedBy),
		"lastUsed": (tok.LastUsedLogicalToOdbc(tok.LastUsed))
	}
	Do res.%Set("active", tok.IsActive(), "boolean")
	Return res
}

ClassMethod ListEvents(clientId As %Integer) As %DynamicArray
{
	Set res = []
	Set sql = "SELECT ID, Created, Kind, Token, Token->Name AS TokenName, Token->Hint AS TokenHint, Actor, Detail "
		_"FROM ApiKeys_Issuer.Event WHERE Client = ? ORDER BY Created DESC, ID DESC"
	Set rs = ..Query(sql, clientId)
	While rs.%Next() {
		Do res.%Push({
			"id": (+rs.ID),
			"created": (..ISOTime(rs.Created)),
			"kind": (rs.Kind),
			"tokenId": (rs.Token),
			"tokenName": (rs.TokenName),
			"tokenHint": (rs.TokenHint),
			"actor": (rs.Actor),
			"detail": (rs.Detail)
		})
	}
	Return res
}

/// Timestamps are stored in UTC: "2026-11-30 12:00:00" -> "2026-11-30T12:00:00Z"
ClassMethod ISOTime(timestamp As %TimeStamp) As %String [ CodeMode = expression ]
{
$SELECT(timestamp="": "", 1: $TRANSLATE(timestamp, " ", "T")_"Z")
}

ClassMethod ScopesArray(scopes As %String) As %DynamicArray [ Private ]
{
	Set res = []
	Set ptr = 0
	Set list = $LISTFROMSTRING(scopes, " ")
	While $LISTNEXT(list, ptr, scope) {
		Do res.%Push(scope)
	}
	Return res
}

ClassMethod Query(
	sql As %String,
	args...) As %SQL.StatementResult [ Private ]
{
	Set rs = ##class(%SQL.Statement).%ExecDirect(, sql, args...)
	$$$ThrowSQLIfError(rs.%SQLCODE, rs.%Message)
	Return rs
}

}
