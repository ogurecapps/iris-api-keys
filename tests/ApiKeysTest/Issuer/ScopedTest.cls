/// Classes that must not compile cannot live in tests/ as files: each test generates its REST class and deletes it afterwards
Class ApiKeysTest.Issuer.ScopedTest Extends ApiKeysTest.TestCase
{

Parameter API = "ApiKeysTest.Generated.ScopedAPI";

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

Method TestMethodModeNotSupported()
{
	Do ..CompileAPI("test:read")
	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Scoped).Validate(..#API, "@method"), "@method is not supported yet")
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

/// A subclass of ApiKeys.Issuer.REST with the given SCOPE and a single route GET /ping
Method CompileAPI(scope As %String) As %Status
{
	Do ..DeleteAPI()

	Set def = ##class(%Dictionary.ClassDefinition).%New()
	Set def.Name = ..#API
	Set def.Super = ##class(ApiKeys.Issuer.REST).%ClassName(1)
	Set def.ProcedureBlock = 1

	Set param = ##class(%Dictionary.ParameterDefinition).%New()
	Set param.Name = "SCOPE"
	Set param.Default = scope
	Do def.Parameters.Insert(param)

	Set xdata = ##class(%Dictionary.XDataDefinition).%New()
	Set xdata.Name = "UrlMap"
	Do xdata.Data.Write("<Routes><Route Url=""/ping"" Method=""GET"" Call=""Ping""/></Routes>")
	Do def.XDatas.Insert(xdata)

	Set method = ##class(%Dictionary.MethodDefinition).%New()
	Set method.Name = "Ping"
	Set method.ClassMethod = 1
	Set method.ReturnType = "%Status"
	Do method.Implementation.WriteLine("	return $$$OK")
	Do def.Methods.Insert(method)

	Do $$$AssertStatusOK(def.%Save(), "Test API class saved")
	Return $SYSTEM.OBJ.Compile(..#API, "-d")
}

Method DeleteAPI()
{
	Do:##class(%Dictionary.ClassDefinition).%ExistsId(..#API) $SYSTEM.OBJ.Delete(..#API, "-d")
}

Method OnAfterOneTest(testname As %String) As %Status
{
	Do ..DeleteAPI()
	Return ##super(testname)
}

}
