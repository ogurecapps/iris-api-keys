/// Classes that must not compile cannot live in tests/ as files: each test generates its classes and deletes them afterwards
Class ApiKeysTest.Issuer.ScopedTest Extends ApiKeysTest.TestCase
{

Parameter API = "ApiKeysTest.Generated.ScopedAPI";

Parameter CONTROLLER = "ApiKeysTest.Generated.ScopedController";

Parameter PING = "<Route Url=""/ping"" Method=""GET"" Call=""Ping""/>";

Method TestEmptyScope()
{
	Set sc = ..CompileAPI("")
	Do $$$AssertStatusNotOK(sc, "Class without SCOPE does not compile")
	Do $$$AssertTrue($SYSTEM.Status.GetErrorText(sc)["parameter SCOPE is required", "Error names the missing parameter")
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
	Do $$$AssertEquals($CLASSMETHOD(..#API, "RequiredScope"), "test:read", "The class scope is required")
}

Method TestMethodMode()
{
	New %request, %response, %ApiKeysToken
	Set methods("Ping") = ..Body("test:write")
	Do $$$AssertStatusOK(..CompileAPI("@method", , .methods), "Class whose route methods require declared scopes compiles")
	Do $$$AssertEquals($CLASSMETHOD(..#API, "RequiredScope"), "", "No scope is required before dispatch")

	Do ..Request("Bearer "_..Issue())
	Do $CLASSMETHOD(..#API, "OnPreDispatch", "/ping", "GET", .cnt)
	Do $$$AssertTrue(cnt, "Any active token passes OnPreDispatch")
}

Method TestMethodWithoutMacro()
{
	Set sc = ..CompileAPI("@method")
	Do $$$AssertStatusNotOK(sc, "Class with a route method without the macro does not compile")
	Do $$$AssertTrue($SYSTEM.Status.GetErrorText(sc)["route GET /ping (Ping) has no", "Error names the route")
}

Method TestMethodUnknownScope()
{
	Set methods("Ping") = ..Body("test:admin")
	Do $$$AssertStatusOK(..SaveAPI("@method", , .methods), "Test API class saved")
	Set sc = ##class(ApiKeys.Issuer.Scoped).Validate(..#API, "@method")
	Do $$$AssertStatusNotOK(sc, "Route method with an undeclared scope fails")
	Do $$$AssertTrue($SYSTEM.Status.GetErrorText(sc)["requires scope 'test:admin'", "Error names the scope")
}

Method TestCallOtherClass()
{
	Set controller("Get") = ..Body("test:read")
	Do ..SaveController(.controller)
	Set methods("Ping") = ..Body("test:write")
	Set routes = ..#PING_"<Route Url=""/item"" Method=""get"" Call="""_..#CONTROLLER_":Get""/>"
	Do $$$AssertStatusOK(..SaveAPI("@method", routes, .methods), "Test API class saved")

	Do $$$AssertStatusOK(##class(ApiKeys.Issuer.Scoped).Validate(..#API, "@method", .scopes), "Routes are valid")
	Do $$$AssertEquals($GET(scopes("GET /item")), "test:read", "Method of another class is checked in that class")
	Do $$$AssertEquals($GET(scopes("GET /ping")), "test:write", "Method of the class itself is checked")
}

Method TestInheritedMethod()
{
	Set routes = "<Route Url=""/scope"" Method=""GET"" Call=""RequiredScope""/>"
	Do $$$AssertStatusOK(..SaveAPI("@method", routes), "Test API class saved")
	Set sc = ##class(ApiKeys.Issuer.Scoped).Validate(..#API, "@method")
	Do $$$AssertStatusNotOK(sc, "Inherited route method fails")
	Do $$$AssertTrue($SYSTEM.Status.GetErrorText(sc)["method RequiredScope is not defined in the source", "Error names the method")
}

Method TestMapForward()
{
	Set methods("Ping") = ..Body("test:read")
	Set routes = ..#PING_"<Map Prefix=""/sub"" Forward="""_..#CONTROLLER_"""/>"
	Do $$$AssertStatusOK(..SaveAPI("@method", routes, .methods), "Test API class saved")

	Do $$$AssertStatusOK(##class(ApiKeys.Issuer.Scoped).Validate(..#API, "@method", .scopes), "Map Forward is skipped")
	Do $$$AssertEquals($ORDER(scopes("")), "GET /ping", "The route is collected")
	Do $$$AssertEquals($ORDER(scopes("GET /ping")), "", "Nothing is collected for Map")
}

Method TestWithoutUrlMap()
{
	Do $$$AssertStatusOK(##class(ApiKeys.Issuer.Scoped).Validate(##class(ApiKeys.Issuer.REST).%ClassName(1), ""), "Class without its own UrlMap is not checked")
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

Method CompileAPI(
	scope As %String,
	routes As %String = {..#PING},
	ByRef methods) As %Status
{
	Do $$$AssertStatusOK(..SaveAPI(scope, routes, .methods), "Test API class saved")
	Return $SYSTEM.OBJ.Compile(..#API, "-d")
}

/// A subclass of ApiKeys.Issuer.REST with the given SCOPE and UrlMap routes, saved without compiling: Validate reads the source.
/// methods(name) = body lines; Ping without a scope check is added unless given
ClassMethod SaveAPI(
	scope As %String,
	routes As %String = {..#PING},
	ByRef methods) As %Status
{
	Merge bodies = methods
	Set:'$DATA(bodies("Ping")) bodies("Ping") = ..Body()
	Set def = ..NewClass(..#API, ##class(ApiKeys.Issuer.REST).%ClassName(1), .bodies)

	Set param = ##class(%Dictionary.ParameterDefinition).%New()
	Set param.Name = "SCOPE"
	Set param.Default = scope
	Do def.Parameters.Insert(param)

	Set xdata = ##class(%Dictionary.XDataDefinition).%New()
	Set xdata.Name = "UrlMap"
	Do xdata.Data.Write("<Routes>"_routes_"</Routes>")
	Do def.XDatas.Insert(xdata)

	Return def.%Save()
}

/// A plain class with route methods for Call="Class:Method"
Method SaveController(ByRef methods)
{
	Set def = ..NewClass(..#CONTROLLER, ##class(%Library.RegisteredObject).%ClassName(1), .methods)
	Do $$$AssertStatusOK(def.%Save(), "Test controller class saved")
}

ClassMethod NewClass(
	name As %String,
	super As %String,
	ByRef methods) As %Dictionary.ClassDefinition
{
	Do:##class(%Dictionary.ClassDefinition).%ExistsId(name) $SYSTEM.OBJ.Delete(name, "-d")

	Set def = ##class(%Dictionary.ClassDefinition).%New()
	Set def.Name = name
	Set def.Super = super
	Set def.ProcedureBlock = 1
	Set def.IncludeCode = "ApiKeys"

	Set methodName = ""
	For {
		Set methodName = $ORDER(methods(methodName), 1, lines)
		Quit:methodName=""
		Set method = ##class(%Dictionary.MethodDefinition).%New()
		Set method.Name = methodName
		Set method.ClassMethod = 1
		Set method.ReturnType = "%Status"
		Set ptr = 0
		While $LISTNEXT(lines, ptr, line) {
			Do method.Implementation.WriteLine($CHAR(9)_line)
		}
		Do def.Methods.Insert(method)
	}
	Return def
}

/// Body of a route method, with $$$RequireScope when a scope is given
ClassMethod Body(scope As %String = "") As %List [ CodeMode = expression ]
{
$SELECT(scope="": "", 1: $LISTBUILD("$$$RequireScope("""_scope_""")"))_$LISTBUILD("Return $$$OK")
}

Method OnAfterOneTest(testname As %String) As %Status
{
	Do:##class(%Dictionary.ClassDefinition).%ExistsId(..#API) $SYSTEM.OBJ.Delete(..#API, "-d")
	Do:##class(%Dictionary.ClassDefinition).%ExistsId(..#CONTROLLER) $SYSTEM.OBJ.Delete(..#CONTROLLER, "-d")
	Return ##super(testname)
}

}
