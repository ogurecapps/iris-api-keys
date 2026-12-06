/// Registries with invalid names cannot live in tests/ as files: the tests generate them and delete them afterwards
Class ApiKeysTest.Issuer.ScopeRegistryTest Extends ApiKeysTest.TestCase
{

Parameter GENERATED = "ApiKeysTest.Generated.Scopes";

Method TestAllIncludesSubclass()
{
	set all = ##class(ApiKeys.Issuer.ScopeRegistry).All()
	do $$$AssertEquals(all."test:read", "Read test data", "Scope of a subclass is in the registry with its description")
	do $$$AssertEquals(all."test:write", "Write test data", "Every scope of a subclass is in the registry")
	do $$$AssertNotTrue(all.%IsDefined("test:admin"), "Undeclared scope is not in the registry")
}

Method TestBaseClassHasNoScopes()
{
	set xdata = ##class(%Dictionary.XDataDefinition).%OpenId(##class(ApiKeys.Issuer.ScopeRegistry).%ClassName(1)_"||Scopes")
	do $$$AssertEquals({}.%FromJSON(xdata.Data).%Size(), 0, "ScopeRegistry itself declares no scopes")
}

Method TestValidNames()
{
	for name="orders:read","events.write","https://example.com/scope" {
		do $$$AssertTrue(##class(ApiKeys.Issuer.ScopeRegistry).IsValidName(name), "Valid name: "_name)
	}
	for name="","a b","a\b","a""b","a"_$char(9)_"b","a"_$char(127),"скоуп" {
		do $$$AssertNotTrue(##class(ApiKeys.Issuer.ScopeRegistry).IsValidName(name), "Invalid name: "_name)
	}
}

Method TestInvalidNameDoesNotCompile()
{
	do ..SaveScopes("{""test:extra"": ""Extra"", ""bad scope"": ""Two scopes in one name""}")
	set sc = $system.OBJ.Compile(..#GENERATED, "-d")
	do $$$AssertStatusNotOK(sc, "Registry with a space in a scope name does not compile")
	do $$$AssertTrue($system.Status.GetErrorText(sc)["'bad scope'", "Error names the scope")
}

Method TestInvalidJSONDoesNotCompile()
{
	do ..SaveScopes("{""test:extra"": ")
	do $$$AssertStatusNotOK($system.OBJ.Compile(..#GENERATED, "-d"), "Registry with invalid JSON does not compile")
}

Method TestAllSkipsInvalidNames()
{
	do ..SaveScopes("{""test:extra"": ""Extra"", ""bad scope"": ""Two scopes in one name"", """": ""Empty name""}")
	set all = ##class(ApiKeys.Issuer.ScopeRegistry).All()
	do $$$AssertEquals(all."test:extra", "Extra", "Valid scope of a class saved without compiling is in the registry")
	do $$$AssertNotTrue(all.%IsDefined("bad scope"), "Name with a space is left out")
	do $$$AssertNotTrue(all.%IsDefined(""), "Empty name is left out")
}

/// Saves a registry subclass without compiling it
Method SaveScopes(json As %String)
{
	do:##class(%Dictionary.ClassDefinition).%ExistsId(..#GENERATED) $system.OBJ.Delete(..#GENERATED, "-d")
	set def = ##class(%Dictionary.ClassDefinition).%New()
	set def.Name = ..#GENERATED
	set def.Super = ##class(ApiKeys.Issuer.ScopeRegistry).%ClassName(1)

	set xdata = ##class(%Dictionary.XDataDefinition).%New()
	set xdata.Name = "Scopes"
	set xdata.MimeType = "application/json"
	do xdata.Data.Write(json)
	do def.XDatas.Insert(xdata)
	do $$$AssertStatusOK(def.%Save(), "Test registry saved")
}

Method OnAfterOneTest(testname As %String) As %Status
{
	do:##class(%Dictionary.ClassDefinition).%ExistsId(..#GENERATED) $system.OBJ.Delete(..#GENERATED, "-d")
	return ##super(testname)
}

}
