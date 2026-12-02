/// Calls the demo API of the issuer container with the token stored for "issuer".
/// Plain HTTP is used only inside the compose network: a real integration must use HTTPS
Class Demo.Client
{

Parameter TARGET = "issuer";

ClassMethod GetPoints() As %Status
{
	Return ..Call("GET", "/demo/api/balance")
}

ClassMethod AddPoints() As %Status
{
	Return ..Call("POST", "/demo/api/add")
}

/// Prints the response status, the WWW-Authenticate header if any, and the body
ClassMethod Call(
	method As %String,
	path As %String) As %Status
{
	Set req = ##class(%Net.HttpRequest).%New()
	Set req.Server = "issuer"
	Set req.Port = 52773
	Set sc = ##class(ApiKeys.Outbound.Credential).Authorize(..#TARGET, req)
	Return:$$$ISERR(sc) sc

	Set sc = req.Send(method, path)
	Return:$$$ISERR(sc) sc

	Set resp = req.HttpResponse
	Write resp.StatusCode, !
	Set challenge = resp.GetHeader("WWW-AUTHENTICATE")
	Write:challenge'="" "WWW-Authenticate: "_challenge, !
	Write $SELECT($ISOBJECT(resp.Data): resp.Data.Read(), 1: resp.Data), !
	Return $$$OK
}

}
