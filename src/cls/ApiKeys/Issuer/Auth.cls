/// Checks the bearer token of the current request, independent of the REST class hierarchy.
/// On denial the response is already written as RFC 6750 requires; the HTTP status is also returned in httpStatus
/// for authorization hooks that set the status themselves.
/// The token found is kept for the request: a route method gets it with Token(), and the client as Token().Client.
Class ApiKeys.Issuer.Auth
{

/// scope = "" checks only the token; scope = Scoped.#NOROUTE answers 404 to a request with a valid token
ClassMethod Authorize(
	scope As %String,
	Output httpStatus As %String) As %Boolean
{
	Kill %ApiKeysToken
	Set httpStatus = ""

	Set header = %request.GetCgiEnv("HTTP_AUTHORIZATION")
	Return:$ZCONVERT($PIECE(header, " "), "L")'="bearer" ..Unauthorized("", .httpStatus)

	Set sc = ##class(ApiKeys.Issuer.Service).FindActive($ZSTRIP($PIECE(header, " ", 2, *), "<>W"), .tok)
	Return:$$$ISERR(sc) ..Unauthorized("invalid_token", .httpStatus)
	Set %ApiKeysToken = tok

	Return:scope=##class(ApiKeys.Issuer.Scoped).#NOROUTE ..NotFound(.httpStatus)
	Return:(scope '= "")&&'tok.Allows(scope) ..Forbidden(scope, .httpStatus)
	Return 1
}

ClassMethod Token() As ApiKeys.Issuer.Token [ CodeMode = expression ]
{
$GET(%ApiKeysToken)
}

ClassMethod Allows(scope As %String) As %Boolean [ CodeMode = expression ]
{
(scope '= "") && $ISOBJECT(..Token()) && %ApiKeysToken.Allows(scope)
}

ClassMethod Unauthorized(
	error As %String,
	Output httpStatus As %String) As %Boolean
{
	Set httpStatus = ##class(%CSP.REST).#HTTP401UNAUTHORIZED
	Set %response.Status = httpStatus
	Do %response.SetHeader("WWW-Authenticate", $SELECT(error="": "Bearer", 1: $$$FormatText("Bearer error=""%1""", error)))
	Write {"error": ($SELECT(error="": "unauthorized", 1: error))}.%ToJSON()
	Return 0
}

ClassMethod NotFound(Output httpStatus As %String) As %Boolean
{
	Set httpStatus = ##class(%CSP.REST).#HTTP404NOTFOUND
	Set %response.Status = httpStatus
	Write {"error": "not_found"}.%ToJSON()
	Return 0
}

ClassMethod Forbidden(
	scope As %String,
	Output httpStatus As %String) As %Boolean
{
	Do ##class(ApiKeys.Issuer.Event).Deny(..Token(), "scope "_scope)
	Set httpStatus = ##class(%CSP.REST).#HTTP403FORBIDDEN
	Set %response.Status = httpStatus
	Do %response.SetHeader("WWW-Authenticate", $$$FormatText("Bearer error=""insufficient_scope"", scope=""%1""", scope))
	Write {"error": "insufficient_scope", "scope": (scope)}.%ToJSON()
	Return 0
}

}
