Class ApiKeysTest.Issuer.ScopeRegistryTest Extends ApiKeysTest.TestCase
{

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

}
