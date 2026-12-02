Include ApiKeys

/// Demo integration API: every route needs points:read, adding points needs points:write as well
Class Demo.Points Extends ApiKeys.Issuer.REST
{

Parameter SCOPE = "points:read";

XData UrlMap [ XMLNamespace = "http://www.intersystems.com/urlmap" ]
{
<Routes>
	<Route Url="/balance" Method="GET" Call="Balance"/>
	<Route Url="/add" Method="POST" Call="Add"/>
</Routes>
}

ClassMethod Balance() As %Status
{
	Write {"client": ($$$ApiKeysToken.Client.Name), "points": 100}.%ToJSON()
	Return $$$OK
}

ClassMethod Add() As %Status
{
	$$$RequireScope("points:write")
	Write {"client": ($$$ApiKeysToken.Client.Name), "added": 10}.%ToJSON()
	Return $$$OK
}

}
