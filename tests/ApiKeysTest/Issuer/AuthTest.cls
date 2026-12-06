Class ApiKeysTest.Issuer.AuthTest Extends ApiKeysTest.TestCase
{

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
	Do $$$AssertNotTrue($ISOBJECT(##class(ApiKeys.Issuer.Auth).Token()), "No token is set")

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
	Do $$$AssertTrue($ISOBJECT(##class(ApiKeys.Issuer.Auth).Token()), "Token is set")
	Do $$$AssertEquals(##class(ApiKeys.Issuer.Auth).Token().Hint, $EXTRACT(token, *-3, *), "The request token is set")
}

Method TestInsufficientScope()
{
	New %request, %response, %ApiKeysToken
	Do ..Request("Bearer "_..Issue())
	Do $$$AssertNotTrue(##class(ApiKeys.Issuer.Auth).Authorize("test:write", .httpStatus), "Token without the scope is denied")
	Do $$$AssertEquals(httpStatus, ##class(%CSP.REST).#HTTP403FORBIDDEN, "403 is returned")
	Do $$$AssertEquals(%response.Status, ##class(%CSP.REST).#HTTP403FORBIDDEN, "403 is set in the response")
	Do $$$AssertEquals(%response.GetHeader("WWW-Authenticate"), "Bearer error=""insufficient_scope"", scope=""test:write""", "Challenge with insufficient_scope")
	Do $$$AssertEquals(..CountEvents(##class(ApiKeys.Issuer.Auth).Token().Client, "deny"), 1, "Denial is logged")
}

Method TestTokenOnlyCheck()
{
	New %request, %response, %ApiKeysToken
	Do ..Request("Bearer "_..Issue())
	Do $$$AssertTrue(##class(ApiKeys.Issuer.Auth).Authorize("", .httpStatus), "Empty scope allows any active token")
	Do $$$AssertTrue($ISOBJECT(##class(ApiKeys.Issuer.Auth).Token()), "Token is set")
}

Method TestTokenIsReset()
{
	New %request, %response, %ApiKeysToken
	Do ..Request("Bearer "_..Issue())
	Do ##class(ApiKeys.Issuer.Auth).Authorize("test:read")
	Do ..Request()
	Do ##class(ApiKeys.Issuer.Auth).Authorize("test:read")
	Do $$$AssertNotTrue($ISOBJECT(##class(ApiKeys.Issuer.Auth).Token()), "Token of the previous request is cleared")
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

Method TestNoRoute()
{
	New %request, %response, %ApiKeysToken
	Set noRoute = ##class(ApiKeys.Issuer.Scoped).#NOROUTE
	Do ..Request("Bearer "_..Issue())
	Do $$$AssertNotTrue(##class(ApiKeys.Issuer.Auth).Authorize(noRoute, .httpStatus), "Request without a route is denied")
	Do $$$AssertEquals(httpStatus, ##class(%CSP.REST).#HTTP404NOTFOUND, "404 is returned")
	Do $$$AssertEquals(%response.Status, ##class(%CSP.REST).#HTTP404NOTFOUND, "404 is set in the response")

	Do ..Request()
	Do ##class(ApiKeys.Issuer.Auth).Authorize(noRoute, .httpStatus)
	Do $$$AssertEquals(httpStatus, ##class(%CSP.REST).#HTTP401UNAUTHORIZED, "Without a token it is 401, not 404")
}

}
