/// Demo integration API: reading the balance needs points:read, adding points needs points:write
Class Demo.Points Extends ApiKeys.Issuer.REST
{

XData UrlMap [ XMLNamespace = "http://www.intersystems.com/urlmap" ]
{
<Routes>
	<Route Url="/balance" Method="GET" Call="Balance"/>
	<Route Url="/add" Method="POST" Call="Add"/>
</Routes>
}

XData UrlScopes
{
<Routes>
	<Route Url="/balance" Method="GET" Scope="points:read"/>
	<Route Url="/add" Method="POST" Scope="points:write"/>
</Routes>
}

ClassMethod Balance() As %Status
{
	Write {"client": (##class(ApiKeys.Issuer.Auth).Token().Client.Name), "points": 100}.%ToJSON()
	Return $$$OK
}

ClassMethod Add() As %Status
{
	Write {"client": (##class(ApiKeys.Issuer.Auth).Token().Client.Name), "added": 10}.%ToJSON()
	Return $$$OK
}

}
