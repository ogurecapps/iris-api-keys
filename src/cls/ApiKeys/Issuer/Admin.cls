/// REST endpoints for the admin UI. Everything is closed by default: the application subclasses this class,
/// overrides Actor() and forwards to the subclass from its own UrlMap, so it runs in the application's session:
/// <Map Prefix="/api-keys" Forward="Demo.ApiKeysAdmin"/>
Class ApiKeys.Issuer.Admin Extends %CSP.REST
{

Parameter CONTENTTYPE = "application/json";

Parameter CHARSET = "UTF-8";

Parameter CONVERTINPUTSTREAM = 1;

XData UrlMap [ XMLNamespace = "http://www.intersystems.com/urlmap" ]
{
<Routes>
    <Route Url="/scopes" Method="GET" Call="ListScopes"/>
    <Route Url="/clients" Method="GET" Call="ListClients"/>
    <Route Url="/clients" Method="POST" Call="CreateClient"/>
    <Route Url="/clients/:id" Method="PUT" Call="UpdateClient"/>
    <Route Url="/clients/:id/tokens" Method="GET" Call="ListTokens"/>
    <Route Url="/clients/:id/tokens" Method="POST" Call="IssueToken"/>
    <Route Url="/tokens/:id" Method="DELETE" Call="RevokeToken"/>
    <Route Url="/clients/:id/events" Method="GET" Call="ListEvents"/>
</Routes>
}

/// Override in the application: id of the current admin, written to CreatedBy, RevokedBy and the log, or "" when access is denied
ClassMethod Actor() As %String
{
	Return ""
}

ClassMethod OnPreDispatch(
	pUrl As %String,
	pMethod As %String,
	ByRef pContinue As %Boolean) As %Status
{
	Set pContinue = ..Actor()'=""
	Return:pContinue $$$OK
	Set %response.Status = ..#HTTP403FORBIDDEN
	Write {"error": "forbidden"}.%ToJSON()
	Return $$$OK
}

ClassMethod ListScopes() As %Status
{
	Write ##class(ApiKeys.Issuer.ScopeRegistry).All().%ToJSON()
	Return $$$OK
}

ClassMethod ListClients() As %Status
{
	Write ##class(ApiKeys.Issuer.Service).ListClients().%ToJSON()
	Return $$$OK
}

/// {"name": "...", "contact": "..."}
ClassMethod CreateClient() As %Status
{
	Set sc = ..ReadBody(.req)
	Return:$$$ISERR(sc) ..Fail(..#HTTP400BADREQUEST, sc)

	Set sc = ##class(ApiKeys.Issuer.Service).CreateClient($ZSTRIP(req.name, "<>WC"), $ZSTRIP(req.contact, "<>WC"), ..Actor(), .client)
	Return:$$$ISERR(sc) ..Fail(..#HTTP400BADREQUEST, sc)

	Write ##class(ApiKeys.Issuer.Service).ClientJSON(client).%ToJSON()
	Return $$$OK
}

/// {"contact": "...", "disabled": true}, a missing field is left as is
ClassMethod UpdateClient(id As %String) As %Status
{
	Set client = ##class(ApiKeys.Issuer.Client).%OpenId(id)
	Return:'$ISOBJECT(client) ..NotFound("Client")
	Set sc = ..ReadBody(.req)
	Return:$$$ISERR(sc) ..Fail(..#HTTP400BADREQUEST, sc)

	Set contact = $ZSTRIP(req.%Get("contact", client.Contact), "<>WC")
	Set sc = ##class(ApiKeys.Issuer.Service).UpdateClient(client, contact, req.%Get("disabled", client.Disabled), ..Actor())
	Return:$$$ISERR(sc) ..Fail(..#HTTP400BADREQUEST, sc)

	Write ##class(ApiKeys.Issuer.Service).ClientJSON(client).%ToJSON()
	Return $$$OK
}

ClassMethod ListTokens(id As %String) As %Status
{
	Return:'##class(ApiKeys.Issuer.Client).%ExistsId(id) ..NotFound("Client")
	Write ##class(ApiKeys.Issuer.Service).ListTokens(id).%ToJSON()
	Return $$$OK
}

/// {"name": "...", "scopes": ["..."], "expiresInDays": 90}. The response is the only place where the token itself is returned
ClassMethod IssueToken(id As %String) As %Status
{
	Set client = ##class(ApiKeys.Issuer.Client).%OpenId(id)
	Return:'$ISOBJECT(client) ..NotFound("Client")
	Set sc = ..ReadBody(.req)
	Return:$$$ISERR(sc) ..Fail(..#HTTP400BADREQUEST, sc)
	Return:req.%GetTypeOf("scopes")'="array" ..Fail(..#HTTP400BADREQUEST, $$$ERROR($$$GeneralError, "scopes must be an array"))
	Return:req.%GetTypeOf("expiresInDays")'="number" ..Fail(..#HTTP400BADREQUEST, $$$ERROR($$$GeneralError, "expiresInDays must be a number"))

	Set scopes = ""
	Set iter = req.scopes.%GetIterator()
	While iter.%GetNext(, .scope) {
		Set scopes = scopes_$LISTBUILD(scope)
	}

	Set sc = ##class(ApiKeys.Issuer.Service).Issue(client, $ZSTRIP(req.name, "<>WC"), scopes, req.expiresInDays, ..Actor(), .token, .tok)
	Return:$$$ISERR(sc) ..Fail(..#HTTP400BADREQUEST, sc)

	Write {"id": (+tok.%Id()), "token": (token), "expiresAt": (##class(ApiKeys.Issuer.Service).ISOTime(tok.ExpiresAt))}.%ToJSON()
	Return $$$OK
}

/// The token is kept with RevokedAt set; revoking it again changes nothing
ClassMethod RevokeToken(id As %String) As %Status
{
	Return:'##class(ApiKeys.Issuer.Token).%ExistsId(id) ..NotFound("Token")
	Set sc = ##class(ApiKeys.Issuer.Service).Revoke(id, ..Actor())
	Return:$$$ISERR(sc) ..Fail(..#HTTP400BADREQUEST, sc)

	Write ##class(ApiKeys.Issuer.Service).TokenJSON(##class(ApiKeys.Issuer.Token).%OpenId(id)).%ToJSON()
	Return $$$OK
}

ClassMethod ListEvents(id As %String) As %Status
{
	Return:'##class(ApiKeys.Issuer.Client).%ExistsId(id) ..NotFound("Client")
	Write ##class(ApiKeys.Issuer.Service).ListEvents(id).%ToJSON()
	Return $$$OK
}

ClassMethod ReadBody(Output req As %DynamicObject) As %Status
{
	Set req = ""
	Try {Set req = {}.%FromJSON(%request.Content)} Catch {}
	Return:'$ISOBJECT(req)||($CLASSNAME(req) '= ##class(%Library.DynamicObject).%ClassName(1)) $$$ERROR($$$GeneralError, "Request body must be a JSON object")
	Return $$$OK
}

ClassMethod NotFound(what As %String) As %Status
{
	Return ..Fail(..#HTTP404NOTFOUND, $$$ERROR($$$GeneralError, what_" not found"))
}

ClassMethod Fail(
	httpStatus As %String,
	sc As %Status) As %Status
{
	Set %response.Status = httpStatus
	Write {"error": ($SYSTEM.Status.GetErrorText(sc))}.%ToJSON()
	Return $$$OK
}

}
