/// Classes that must not compile cannot live in tests/ as files: each test generates its classes and deletes them afterwards
Class ApiKeysTest.Issuer.ScopedTest Extends ApiKeysTest.TestCase
{

Parameter API = "ApiKeysTest.Generated.ScopedAPI";

Parameter CHILD = "ApiKeysTest.Generated.ScopedChild";

Parameter PING = "<Route Url=""/ping"" Method=""GET"" Call=""Ping""/>";

Parameter ITEMS = "<Route Url=""/items/:id"" Method=""GET,put"" Call=""Ping""/>";

Parameter SCOPES = "<Route Url=""/ping"" Method=""GET"" Scope=""test:read""/><Route Url=""/items/:id"" Method=""GET"" Scope=""test:read""/><Route Url=""/items/:id"" Method=""PUT"" Scope=""test:write""/>";

Method TestEmptyScope()
{
	Set sc = ..CompileAPI("")
	Do $$$AssertStatusNotOK(sc, "Class without SCOPE and UrlScopes does not compile")
	Do $$$AssertTrue($SYSTEM.Status.GetErrorText(sc)["parameter SCOPE or XData UrlScopes is required", "Error names what is missing")
}

Method TestUnknownScope()
{
	Set sc = ..CompileAPI("test:admin")
	Do $$$AssertStatusNotOK(sc, "Class with an undeclared scope does not compile")
	Do $$$AssertTrue($SYSTEM.Status.GetErrorText(sc)["scope 'test:admin' is not declared", "Error names the scope")
}

Method TestValidScope()
{
	Do $$$AssertStatusOK(..CompileAPI("test:read"), "Class with a declared scope compiles")
	Do $$$AssertEquals($CLASSMETHOD(..#API, "RequiredScope", "/ping", "GET"), "test:read", "The class scope is required")
	Do $$$AssertEquals($CLASSMETHOD(..#API, "RequiredScope", "/unknown", "GET"), "test:read", "The class scope does not depend on the route")
}

Method TestWithoutRoutes()
{
	Do $$$AssertStatusOK(##class(ApiKeys.Issuer.Scoped).Validate(##class(ApiKeys.Issuer.REST).%ClassName(1), ""), "Class without routes is not checked")
}

Method TestInheritedUrlMap()
{
	Do ..CompileAPI("test:read")
	Set sc = ..CompileChild("test:admin")
	Do $$$AssertStatusNotOK(sc, "Subclass with an inherited UrlMap is checked too")
	Do $$$AssertTrue($SYSTEM.Status.GetErrorText(sc)["scope 'test:admin' is not declared", "Error names the scope")
}

Method TestExtend()
{
	Set sc = ..CompileAPI("test:read", , , 1)
	Do $$$AssertStatusNotOK(sc, "UrlMap with Extend=""true"" does not compile")
	Do $$$AssertTrue($SYSTEM.Status.GetErrorText(sc)["Extend", "Error names Extend")
}

Method TestOnPreDispatch()
{
	New %request, %response, %ApiKeysToken
	Do ..CompileAPI("test:read")

	Do ..Request("Bearer "_..Issue())
	Do $CLASSMETHOD(..#API, "OnPreDispatch", "/ping", "GET", .cnt)
	Do $$$AssertTrue(cnt, "Token with the class scope passes")

	Do ..Request("Bearer "_..Issue($LISTBUILD("test:write")))
	Do $CLASSMETHOD(..#API, "OnPreDispatch", "/ping", "GET", .cnt)
	Do $$$AssertNotTrue(cnt, "Token without the class scope is stopped")
	Do $$$AssertEquals(%response.Status, ##class(%CSP.REST).#HTTP403FORBIDDEN, "403 for a missing scope")

	Do ..Request()
	Do $CLASSMETHOD(..#API, "OnPreDispatch", "/ping", "GET", .cnt)
	Do $$$AssertNotTrue(cnt, "Request without a token is stopped")
	Do $$$AssertEquals(%response.Status, ##class(%CSP.REST).#HTTP401UNAUTHORIZED, "401 for a missing token")
}

Method TestRouteScopes()
{
	Do $$$AssertStatusOK(..CompileAPI("", ..#PING_..#ITEMS, ..#SCOPES), "Class with a scope for every route compiles")
	Set noRoute = ##class(ApiKeys.Issuer.Scoped).#NOROUTE
	Do $$$AssertEquals($CLASSMETHOD(..#API, "RequiredScope", "/ping", "GET"), "test:read", "Scope of a route")
	Do $$$AssertEquals($CLASSMETHOD(..#API, "RequiredScope", "/items/5", "GET"), "test:read", "Route with a parameter")
	Do $$$AssertEquals($CLASSMETHOD(..#API, "RequiredScope", "/items/5", "put"), "test:write", "Method of a route is case-insensitive")
	Do $$$AssertEquals($CLASSMETHOD(..#API, "RequiredScope", "/items/5/more", "GET"), noRoute, "A parameter matches one path segment")
	Do $$$AssertEquals($CLASSMETHOD(..#API, "RequiredScope", "/ping", "POST"), noRoute, "Other method of a route matches no route")
	Do $$$AssertEquals($CLASSMETHOD(..#API, "RequiredScope", "/unknown", "GET"), noRoute, "Unknown URL matches no route")

	Do ##class(ApiKeys.Issuer.Scoped).Validate(..#API, "", .routes)
	Do $$$AssertEquals(routes, 3, "One entry for each method of a route")
	Do $$$AssertEquals(routes(3), $LISTBUILD("R", "/items/:id", "PUT", "test:write"), "Route, method and scope are returned")
}

Method TestRouteScopesOnPreDispatch()
{
	New %request, %response, %ApiKeysToken
	Do ..CompileAPI("", ..#PING_..#ITEMS, ..#SCOPES)
	Set token = ..Issue()

	Do ..Request("Bearer "_token)
	Do $CLASSMETHOD(..#API, "OnPreDispatch", "/items/5", "GET", .cnt)
	Do $$$AssertTrue(cnt, "Token with the route scope passes")

	Do ..Request("Bearer "_token)
	Do $CLASSMETHOD(..#API, "OnPreDispatch", "/items/5", "PUT", .cnt)
	Do $$$AssertNotTrue(cnt, "Token without the route scope is stopped")
	Do $$$AssertEquals(%response.Status, ##class(%CSP.REST).#HTTP403FORBIDDEN, "403 for a missing scope")

	Do ..Request("Bearer "_token)
	Do $CLASSMETHOD(..#API, "OnPreDispatch", "/unknown", "GET", .cnt)
	Do $$$AssertNotTrue(cnt, "Request without a route is stopped")
	Do $$$AssertEquals(%response.Status, ##class(%CSP.REST).#HTTP404NOTFOUND, "404 for an unknown URL")
}

Method TestRouteWithoutScope()
{
	Set sc = ..CompileAPI("", ..#PING_..#ITEMS, "<Route Url=""/ping"" Method=""GET"" Scope=""test:read""/>")
	Do $$$AssertStatusNotOK(sc, "Class with a route without a scope does not compile")
	Do $$$AssertTrue($SYSTEM.Status.GetErrorText(sc)["route GET /items/:id has no scope", "Error names the route")
}

Method TestRouteUnknownScope()
{
	Set sc = ..CompileAPI("", ..#PING, "<Route Url=""/ping"" Method=""GET"" Scope=""test:admin""/>")
	Do $$$AssertStatusNotOK(sc, "Route with an undeclared scope does not compile")
	Do $$$AssertTrue($SYSTEM.Status.GetErrorText(sc)["requires scope 'test:admin'", "Error names the scope")
}

Method TestScopeOfMissingRoute()
{
	Set sc = ..CompileAPI("", ..#PING, "<Route Url=""/ping"" Method=""GET"" Scope=""test:read""/><Route Url=""/pong"" Method=""GET"" Scope=""test:read""/>")
	Do $$$AssertStatusNotOK(sc, "Scope of a route that is not in UrlMap does not compile")
	Do $$$AssertTrue($SYSTEM.Status.GetErrorText(sc)["route GET /pong that is not in UrlMap", "Error names the route")
}

Method TestBothModes()
{
	Set sc = ..CompileAPI("test:read", ..#PING, "<Route Url=""/ping"" Method=""GET"" Scope=""test:read""/>")
	Do $$$AssertStatusNotOK(sc, "SCOPE and UrlScopes together do not compile")
	Do $$$AssertTrue($SYSTEM.Status.GetErrorText(sc)["either parameter SCOPE or XData UrlScopes", "Error explains the choice")
}

Method TestDisabledRoute()
{
	Set routes = ..#PING_"<Route Url=""/old"" Method=""GET"" Call=""Ping"" Disabled=""true""/>"
	Do $$$AssertStatusOK(..CompileAPI("", routes, "<Route Url=""/ping"" Method=""GET"" Scope=""test:read""/>"), "Disabled route needs no scope")
	Do $$$AssertEquals($CLASSMETHOD(..#API, "RequiredScope", "/old", "GET"), ##class(ApiKeys.Issuer.Scoped).#NOROUTE, "Disabled route matches nothing")
}

Method TestMapForward()
{
	Set routes = "<Map Prefix=""/sub"" Forward="""_..#CHILD_"""/>"_..#PING
	Do $$$AssertStatusOK(..CompileAPI("", routes, "<Route Url=""/ping"" Method=""GET"" Scope=""test:read""/>"), "Map needs no scope")
	Do $$$AssertEquals($CLASSMETHOD(..#API, "RequiredScope", "/sub/x", "GET"), "", "Map requires only a token: the forwarded class checks its routes")
	Do $$$AssertEquals($CLASSMETHOD(..#API, "RequiredScope", "/ping", "GET"), "test:read", "Route after a Map keeps its scope")
}

/// A subclass of ApiKeys.Issuer.REST with the given SCOPE, UrlMap routes and, unless empty, XData UrlScopes
Method CompileAPI(
	scope As %String,
	routes As %String = {..#PING},
	urlScopes As %String = "",
	extend As %Boolean = 0) As %Status
{
	Set def = ..NewClass(..#API, ##class(ApiKeys.Issuer.REST).%ClassName(1), scope)

	Set xdata = ##class(%Dictionary.XDataDefinition).%New()
	Set xdata.Name = "UrlMap"
	Do xdata.Data.Write($SELECT(extend: "<Routes Extend=""true"">", 1: "<Routes>")_routes_"</Routes>")
	Do def.XDatas.Insert(xdata)

	If urlScopes'="" {
		Set xdata = ##class(%Dictionary.XDataDefinition).%New()
		Set xdata.Name = "UrlScopes"
		Do xdata.Data.Write("<Routes>"_urlScopes_"</Routes>")
		Do def.XDatas.Insert(xdata)
	}

	Set method = ##class(%Dictionary.MethodDefinition).%New()
	Set method.Name = "Ping"
	Set method.ClassMethod = 1
	Set method.ReturnType = "%Status"
	Do method.Implementation.WriteLine($CHAR(9)_"Return $$$OK")
	Do def.Methods.Insert(method)

	Do $$$AssertStatusOK(def.%Save(), "Test API class saved")
	Return $SYSTEM.OBJ.Compile(..#API, "-d")
}

/// A subclass of the test API without its own UrlMap
Method CompileChild(scope As %String) As %Status
{
	Do $$$AssertStatusOK(..NewClass(..#CHILD, ..#API, scope).%Save(), "Test subclass saved")
	Return $SYSTEM.OBJ.Compile(..#CHILD, "-d")
}

ClassMethod NewClass(
	name As %String,
	super As %String,
	scope As %String) As %Dictionary.ClassDefinition
{
	Do:##class(%Dictionary.ClassDefinition).%ExistsId(name) $SYSTEM.OBJ.Delete(name, "-d")

	Set def = ##class(%Dictionary.ClassDefinition).%New()
	Set def.Name = name
	Set def.Super = super
	Set def.ProcedureBlock = 1

	Set param = ##class(%Dictionary.ParameterDefinition).%New()
	Set param.Name = "SCOPE"
	Set param.Default = scope
	Do def.Parameters.Insert(param)
	Return def
}

Method OnAfterOneTest(testname As %String) As %Status
{
	Do:##class(%Dictionary.ClassDefinition).%ExistsId(..#CHILD) $SYSTEM.OBJ.Delete(..#CHILD, "-d")
	Do:##class(%Dictionary.ClassDefinition).%ExistsId(..#API) $SYSTEM.OBJ.Delete(..#API, "-d")
	Return ##super(testname)
}

}
