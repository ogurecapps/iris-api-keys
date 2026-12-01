Include ApiKeys

/// Every test news %request, %response and %ApiKeysToken and builds a fake request with Request()
Class ApiKeysTest.Issuer.AuthTest Extends ApiKeysTest.TestCase
{

ClassMethod Request(header As %String = "")
{
	Set %request = ##class(%CSP.Request).%New()
	Set:header'="" %request.CgiEnvs("HTTP_AUTHORIZATION") = header
	Set %response = ##class(%CSP.Response).%New()
}

Method Issue(scopes As %List = {$LISTBUILD("test:read")}) As %String
{
	Set sc = ##class(ApiKeys.Issuer.Service).Issue(..NewClient(), "t", scopes, 30, "test", .token)
	Do $$$AssertStatusOK(sc, "Test token issued")
	Return token
}

ClassMethod Guarded(Output reached As %Boolean) As %Status
{
	Set reached = 0
	$$$RequireScope("test:write")
	Set reached = 1
	Return $$$OK
}

Method TestNoHeader()
{
	New %request, %response, %ApiKeysToken
	Do ..Request()
	Do $$$AssertNotTrue(##class(ApiKeys.Issuer.Auth).Authorize("test:read", .httpStatus), "Request without a header is denied")
	Do $$$AssertEquals(httpStatus, ##class(%CSP.REST).#HTTP401UNAUTHORIZED, "401 is returned")
	Do $$$AssertEquals(%response.Status, ##class(%CSP.REST).#HTTP401UNAUTHORIZED, "401 is set in the response")
	Do $$$AssertEquals(%response.GetHeader("WWW-Authenticate"), "Bearer", "Challenge without an error code")
}

Method TestNotBearer()
{
	New %request, %response, %ApiKeysToken
	Do ..Request("Basic dXNlcjpwYXNz")
	Do $$$AssertNotTrue(##class(ApiKeys.Issuer.Auth).Authorize("test:read", .httpStatus), "Basic authorization is denied")
	Do $$$AssertEquals(httpStatus, ##class(%CSP.REST).#HTTP401UNAUTHORIZED, "401 is returned")
	Do $$$AssertEquals(%response.GetHeader("WWW-Authenticate"), "Bearer", "Challenge without an error code")
}

Method TestInvalidToken()
{
	New %request, %response, %ApiKeysToken
	Do ..Request("Bearer test_"_$TRANSLATE($JUSTIFY("", 40), " ", "0"))
	Do $$$AssertNotTrue(##class(ApiKeys.Issuer.Auth).Authorize("test:read", .httpStatus), "Unknown token is denied")
	Do $$$AssertEquals(httpStatus, ##class(%CSP.REST).#HTTP401UNAUTHORIZED, "401 is returned")
	Do $$$AssertEquals(%response.GetHeader("WWW-Authenticate"), "Bearer error=""invalid_token""", "Challenge with invalid_token")
	Do $$$AssertNotTrue($ISOBJECT($$$ApiKeysToken), "No token is set")

	Do ..Request("Bearer ")
	Do $$$AssertNotTrue(##class(ApiKeys.Issuer.Auth).Authorize("test:read", .httpStatus), "Empty token is denied")
	Do $$$AssertEquals(httpStatus, ##class(%CSP.REST).#HTTP401UNAUTHORIZED, "401 is returned for an empty token")
}

Method TestInactiveToken()
{
	New %request, %response, %ApiKeysToken
	Set token = ..Issue()
	Do ##class(ApiKeys.Issuer.Service).FindActive(token, .tok)
	Do ##class(ApiKeys.Issuer.Service).Revoke(tok.%Id(), "test")
	Kill tok

	Do ..Request("Bearer "_token)
	Do $$$AssertNotTrue(##class(ApiKeys.Issuer.Auth).Authorize("test:read", .httpStatus), "Revoked token is denied")
	Do $$$AssertEquals(%response.GetHeader("WWW-Authenticate"), "Bearer error=""invalid_token""", "Challenge with invalid_token")
}

Method TestSuccess()
{
	New %request, %response, %ApiKeysToken
	Set token = ..Issue()
	Do ..Request("bearer  "_token_" ")
	Do $$$AssertTrue(##class(ApiKeys.Issuer.Auth).Authorize("test:read", .httpStatus), "Token with the scope is allowed")
	Do $$$AssertEquals(httpStatus, "", "No error status")
	Do $$$AssertEquals(%response.Status, "200 OK", "Response status is untouched")
	Do $$$AssertTrue($ISOBJECT($$$ApiKeysToken), "Token is set")
	Do $$$AssertEquals($$$ApiKeysToken.Hint, $EXTRACT(token, *-3, *), "The request token is set")
}

Method TestInsufficientScope()
{
	New %request, %response, %ApiKeysToken
	Do ..Request("Bearer "_..Issue())
	Do $$$AssertNotTrue(##class(ApiKeys.Issuer.Auth).Authorize("test:write", .httpStatus), "Token without the scope is denied")
	Do $$$AssertEquals(httpStatus, ##class(%CSP.REST).#HTTP403FORBIDDEN, "403 is returned")
	Do $$$AssertEquals(%response.Status, ##class(%CSP.REST).#HTTP403FORBIDDEN, "403 is set in the response")
	Do $$$AssertEquals(%response.GetHeader("WWW-Authenticate"), "Bearer error=""insufficient_scope"", scope=""test:write""", "Challenge with insufficient_scope")
	Do $$$AssertEquals(..CountEvents($$$ApiKeysToken.Client, "deny"), 1, "Denial is logged")
}

Method TestTokenOnlyCheck()
{
	New %request, %response, %ApiKeysToken
	Do ..Request("Bearer "_..Issue())
	Do $$$AssertTrue(##class(ApiKeys.Issuer.Auth).Authorize("", .httpStatus), "Empty scope allows any active token")
	Do $$$AssertTrue($ISOBJECT($$$ApiKeysToken), "Token is set")
}

Method TestTokenIsReset()
{
	New %request, %response, %ApiKeysToken
	Do ..Request("Bearer "_..Issue())
	Do ##class(ApiKeys.Issuer.Auth).Authorize("test:read")
	Do ..Request()
	Do ##class(ApiKeys.Issuer.Auth).Authorize("test:read")
	Do $$$AssertNotTrue($ISOBJECT($$$ApiKeysToken), "Token of the previous request is cleared")
}

Method TestAllows()
{
	New %request, %response, %ApiKeysToken
	Do $$$AssertNotTrue(##class(ApiKeys.Issuer.Auth).Allows("test:read"), "Nothing is allowed without a token")

	Do ..Request("Bearer "_..Issue())
	Do ##class(ApiKeys.Issuer.Auth).Authorize("")
	Do $$$AssertTrue(##class(ApiKeys.Issuer.Auth).Allows("test:read"), "Scope of the token is allowed")
	Do $$$AssertNotTrue(##class(ApiKeys.Issuer.Auth).Allows("test:write"), "Other scope is denied")
	Do $$$AssertNotTrue(##class(ApiKeys.Issuer.Auth).Allows(""), "Empty scope is denied")
}

Method TestRequireScope()
{
	New %request, %response, %ApiKeysToken
	Do ..Request("Bearer "_..Issue($LISTBUILD("test:read", "test:write")))
	Do ##class(ApiKeys.Issuer.Auth).Authorize("")
	Do $$$AssertStatusOK(..Guarded(.reached), "Method returns OK")
	Do $$$AssertTrue(reached, "Method with the scope runs to the end")

	Do ..Request("Bearer "_..Issue())
	Do ##class(ApiKeys.Issuer.Auth).Authorize("")
	Do $$$AssertStatusOK(..Guarded(.reached), "Denied method still returns OK")
	Do $$$AssertNotTrue(reached, "Method without the scope stops at the macro")
	Do $$$AssertEquals(%response.Status, ##class(%CSP.REST).#HTTP403FORBIDDEN, "403 is set in the response")
}

}
