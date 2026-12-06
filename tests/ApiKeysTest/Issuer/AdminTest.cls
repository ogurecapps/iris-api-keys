/// The admin subclass with Actor() is generated, not a file in tests/: see ApiKeysTest.TestCase
Class ApiKeysTest.Issuer.AdminTest Extends ApiKeysTest.TestCase
{

Parameter ADMIN = "ApiKeysTest.Generated.Admin";

Parameter ACTOR = "tester";

Method TestDeniedByDefault()
{
	New %request, %response
	Do ..Request()
	Do ##class(ApiKeys.Issuer.Admin).OnPreDispatch("/clients", "GET", .cnt)
	Do $$$AssertNotTrue(cnt, "Without Actor() every route is closed")
	Do $$$AssertEquals(%response.Status, ##class(%CSP.REST).#HTTP403FORBIDDEN, "403 is set in the response")

	Do ..Request()
	Do $CLASSMETHOD(..#ADMIN, "OnPreDispatch", "/clients", "GET", .cnt)
	Do $$$AssertTrue(cnt, "Routes are open when Actor() returns an id")
}

Method TestListScopes()
{
	Set res = ..Call(.status, "ListScopes")
	Do $$$AssertEquals(res."test:read", "Read test data", "Scopes are returned with descriptions")
}

Method TestCreateClient()
{
	Set name = ..ClientName()
	Set res = ..Call(.status, "CreateClient", {"name": (" "_name_" "), "contact": "ops@example.com"})
	Set client = ##class(ApiKeys.Issuer.Client).%OpenId(res.id)
	Do:$ISOBJECT(client) ..Track(client)
	Do $$$AssertTrue($ISOBJECT(client), "Client is created")
	Do $$$AssertEquals(res.name, name, "Name is trimmed")
	Do $$$AssertEquals(res.contact, "ops@example.com", "Contact is saved")
	Do $$$AssertEquals(..CountEvents(client, "client"), 1, "Creation is logged")

	Set res = ..Call(.status, "CreateClient", {"name": (name)})
	Do $$$AssertEquals(status, ##class(%CSP.REST).#HTTP400BADREQUEST, "Duplicate name is rejected")
	Do $$$AssertTrue(res.error'="", "Error text is returned")

	Set res = ..Call(.status, "CreateClient")
	Do $$$AssertEquals(status, ##class(%CSP.REST).#HTTP400BADREQUEST, "Request without a body is rejected")
}

Method TestUpdateClient()
{
	Set client = ..NewClient()
	Set res = ..Call(.status, "UpdateClient", {"disabled": true}, client.%Id())
	Do $$$AssertTrue(res.disabled, "Updated client is returned")
	Do client.%Reload()
	Do $$$AssertTrue(client.Disabled, "Client is disabled")
	Do $$$AssertEquals(client.Contact, "", "Missing field is left as is")
	Do $$$AssertEquals(..CountEvents(client, "client"), 1, "Change is logged")

	Do ..Call(.status, "UpdateClient", {"disabled": true}, client.%Id())
	Do $$$AssertEquals(..CountEvents(client, "client"), 1, "Nothing is logged without changes")

	Do ..Call(.status, "UpdateClient", {"disabled": false}, 0)
	Do $$$AssertEquals(status, ##class(%CSP.REST).#HTTP404NOTFOUND, "404 for an unknown client")
}

Method TestIssueToken()
{
	Set client = ..NewClient()
	Set res = ..Call(.status, "IssueToken", {"name": "ci", "scopes": ["test:read"], "expiresInDays": 30}, client.%Id())
	Do $$$AssertEquals($PIECE(res.token, "_"), "test", "Token is returned")
	Do $$$AssertTrue(res.expiresAt["T", "Expiry date is returned")

	Set list = ..Call(.status, "ListTokens", , client.%Id())
	Do $$$AssertEquals(list.%Size(), 1, "Token is in the list")
	Set item = list.%Get(0)
	Do $$$AssertEquals(item.id, res.id, "Same token")
	Do $$$AssertEquals(item.hint, $EXTRACT(res.token, *-3, *), "Hint is the end of the token")
	Do $$$AssertEquals(item.createdBy, ..#ACTOR, "Actor is the issuer")
	Do $$$AssertNotTrue(item.%ToJSON()[res.token, "Token itself is returned only once")
	Do $$$AssertNotTrue(item.%ToJSON()[##class(ApiKeys.Issuer.Service).Hash(res.token), "Hash is never returned")
}

Method TestIssueTokenErrors()
{
	Set client = ..NewClient()
	Set res = ..Call(.status, "IssueToken", {"name": "ci", "scopes": ["test:admin"], "expiresInDays": 30}, client.%Id())
	Do $$$AssertEquals(status, ##class(%CSP.REST).#HTTP400BADREQUEST, "Unknown scope is rejected")
	Do $$$AssertTrue(res.error["Unknown scope: test:admin", "Error names the scope")

	Do ..Call(.status, "IssueToken", {"name": "ci", "scopes": "test:read", "expiresInDays": 30}, client.%Id())
	Do $$$AssertEquals(status, ##class(%CSP.REST).#HTTP400BADREQUEST, "Scopes must be an array")

	Do ..Call(.status, "IssueToken", {"name": "ci", "scopes": ["test:read"], "expiresInDays": 30}, 0)
	Do $$$AssertEquals(status, ##class(%CSP.REST).#HTTP404NOTFOUND, "404 for an unknown client")
}

Method TestIssueTokenLifetime()
{
	Set client = ..NewClient()
	Set ^ApiKeys.Config("AllowNoExpiry") = 1

	Set res = ..Call(.status, "IssueToken", {"name": "ci", "scopes": ["test:read"]}, client.%Id())
	Do $$$AssertEquals(status, ##class(%CSP.REST).#HTTP400BADREQUEST, "Missing expiresInDays is rejected, not read as no expiry")
	Do $$$AssertTrue(res.error["expiresInDays", "Error names the field")

	Do ..Call(.status, "IssueToken", {"name": "ci", "scopes": ["test:read"], "expiresInDays": "30"}, client.%Id())
	Do $$$AssertEquals(status, ##class(%CSP.REST).#HTTP400BADREQUEST, "String lifetime is rejected")

	Do ..Call(.status, "IssueToken", {"name": "ci", "scopes": ["test:read"], "expiresInDays": 1.5}, client.%Id())
	Do $$$AssertEquals(status, ##class(%CSP.REST).#HTTP400BADREQUEST, "Fractional lifetime is rejected")

	Set res = ..Call(.status, "IssueToken", {"name": "ci", "scopes": ["test:read"], "expiresInDays": 0}, client.%Id())
	Do $$$AssertNotEquals(res.token, "", "Explicit 0 issues a token without expiry when AllowNoExpiry is set")
	Do $$$AssertEquals(res.expiresAt, "", "Token has no expiry date")
}

Method TestRevokeToken()
{
	Set tok = ..NewToken(..NewClient())
	Set res = ..Call(.status, "RevokeToken", , tok.%Id())
	Do $$$AssertNotTrue(res.active, "Revoked token is not active")
	Do $$$AssertEquals(res.revokedBy, ..#ACTOR, "Actor is the revoker")
	Do $$$AssertTrue(##class(ApiKeys.Issuer.Token).%ExistsId(tok.%Id()), "Revoked token is kept")

	Do ..Call(.status, "RevokeToken", , 0)
	Do $$$AssertEquals(status, ##class(%CSP.REST).#HTTP404NOTFOUND, "404 for an unknown token")
}

Method TestListEvents()
{
	Set client = ..NewClient()
	Do ..Call(.status, "IssueToken", {"name": "ci", "scopes": ["test:read"], "expiresInDays": 30}, client.%Id())
	Set events = ..Call(.status, "ListEvents", , client.%Id())
	Do $$$AssertEquals(events.%Size(), 1, "Issue is logged")
	Do $$$AssertEquals(events.%Get(0).kind, "issue", "Event kind")
	Do $$$AssertEquals(events.%Get(0).actor, ..#ACTOR, "Event actor")

	Do ..Call(.status, "ListEvents", , 0)
	Do $$$AssertEquals(status, ##class(%CSP.REST).#HTTP404NOTFOUND, "404 for an unknown client")
}

/// Calls a route method of the test admin class with a JSON body and returns the parsed response
Method Call(
	Output status As %String,
	method As %String,
	body As %DynamicObject = "",
	args...) As %DynamicAbstractObject
{
	New %request, %response
	Do ..Request()
	If $ISOBJECT(body) {
		Set %request.Content = ##class(%Stream.TmpCharacter).%New()
		Do %request.Content.Write(body.%ToJSON())
	}

	Set file = ##class(%File).TempFilename("json")
	Set io = $IO
	Open file:"WNS":1
	Use file
	Try {
		Set sc = $CLASSMETHOD(..#ADMIN, method, args...)
	} Catch ex {
		Set sc = ex.AsStatus()
	}
	Use io
	Close file
	Do $$$AssertStatusOK(sc, method_" returns OK")
	Set status = %response.Status

	Set stream = ##class(%Stream.FileCharacter).%New()
	Do stream.LinkToFile(file)
	Set res = {}.%FromJSON(stream)
	Kill stream
	Do ##class(%File).Delete(file)
	Return res
}

Method OnBeforeAllTests() As %Status
{
	Set sc = ##super()
	Return:$$$ISERR(sc) sc

	Set def = ##class(%Dictionary.ClassDefinition).%New()
	Set def.Name = ..#ADMIN
	Set def.Super = ##class(ApiKeys.Issuer.Admin).%ClassName(1)
	Set def.ProcedureBlock = 1

	Set method = ##class(%Dictionary.MethodDefinition).%New()
	Set method.Name = "Actor"
	Set method.ClassMethod = 1
	Set method.ReturnType = "%String"
	Do method.Implementation.WriteLine($CHAR(9)_"Return """_..#ACTOR_"""")
	Do def.Methods.Insert(method)

	Set sc = def.%Save()
	Return:$$$ISERR(sc) sc
	Return $SYSTEM.OBJ.Compile(..#ADMIN, "-d")
}

Method OnAfterAllTests() As %Status
{
	Do:##class(%Dictionary.ClassDefinition).%ExistsId(..#ADMIN) $SYSTEM.OBJ.Delete(..#ADMIN, "-d")
	Return ##super()
}

}
