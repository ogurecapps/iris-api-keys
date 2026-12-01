/// Creates issuer test data and deletes it after each test.
/// Each test starts with ^ApiKeys.Config holding only Prefix = "test"; the original settings are restored afterwards.
Class ApiKeysTest.TestCase Extends %UnitTest.TestCase
{

Parameter REGISTRY = "ApiKeysTest.Scopes";

Property ClientIds As %List;

Property SavedConfig [ MultiDimensional ];

Property RegistryCreated As %Boolean [ InitialExpression = 0 ];

ClassMethod Timestamp(days As %Integer = 0) As %TimeStamp [ CodeMode = expression ]
{
$SYSTEM.SQL.Functions.DATEADD("dd", days, $ZDATETIME($ZTIMESTAMP, 3))
}

Method NewClient(disabled As %Boolean = 0) As ApiKeys.Issuer.Client
{
	Set client = ##class(ApiKeys.Issuer.Client).%New()
	Set client.Name = ..ClientName()
	Set client.Disabled = disabled
	Do $$$AssertStatusOK(client.%Save(), "Test client saved")
	Do ..Track(client)
	Return client
}

ClassMethod ClientName() As %String [ CodeMode = expression ]
{
"apikeys-test-"_$SYSTEM.Util.CreateGUID()
}

/// Registers a client created outside NewClient for cleanup
Method Track(client As ApiKeys.Issuer.Client)
{
	Set ..ClientIds = ..ClientIds_$LISTBUILD(client.%Id())
}

Method NewToken(
	client As ApiKeys.Issuer.Client,
	scopes As %String = "test:read") As ApiKeys.Issuer.Token
{
	Set tok = ##class(ApiKeys.Issuer.Token).%New()
	Set tok.Client = client
	Set tok.Name = "test"
	Set tok.Scopes = scopes
	Set tok.TokenHash = ##class(ApiKeys.Issuer.Service).Hash($SYSTEM.Encryption.GenCryptRand(32))
	Do $$$AssertStatusOK(tok.%Save(), "Test token saved")
	Return tok
}

/// Issues a token to a new client, returns the token itself
Method Issue(scopes As %List = {$LISTBUILD("test:read")}) As %String
{
	Set sc = ##class(ApiKeys.Issuer.Service).Issue(..NewClient(), "t", scopes, 30, "test", .token)
	Do $$$AssertStatusOK(sc, "Test token issued")
	Return token
}

/// Builds a fake CSP request. The calling test must new %request, %response and %ApiKeysToken first
ClassMethod Request(header As %String = "")
{
	Set %request = ##class(%CSP.Request).%New()
	Set:header'="" %request.CgiEnvs("HTTP_AUTHORIZATION") = header
	Set %response = ##class(%CSP.Response).%New()
}

ClassMethod CountEvents(
	client As ApiKeys.Issuer.Client,
	kind As %String) As %Integer
{
	Set clientId = client.%Id()
	&sql(SELECT COUNT(*) INTO :count FROM ApiKeys_Issuer.Event WHERE Client = :clientId AND Kind = :kind)
	Return count
}

Method OnBeforeAllTests() As %Status
{
	Return:##class(%Dictionary.ClassDefinition).%ExistsId(..#REGISTRY) $$$OK

	Set def = ##class(%Dictionary.ClassDefinition).%New()
	Set def.Name = ..#REGISTRY
	Set def.Super = ##class(ApiKeys.Issuer.ScopeRegistry).%ClassName(1)

	Set xdata = ##class(%Dictionary.XDataDefinition).%New()
	Set xdata.Name = "Scopes"
	Set xdata.MimeType = "application/json"
	Do xdata.Data.Write({"test:read": "Read test data", "test:write": "Write test data"}.%ToJSON())
	Do def.XDatas.Insert(xdata)

	Set sc = def.%Save()
	Set:$$$ISOK(sc) ..RegistryCreated = 1
	Return sc
}

Method OnAfterAllTests() As %Status
{
	Return:'..RegistryCreated $$$OK
	Set ..RegistryCreated = 0
	Return ##class(%Dictionary.ClassDefinition).%DeleteId(..#REGISTRY)
}

Method OnBeforeOneTest(testname As %String) As %Status
{
	Kill ..SavedConfig
	Merge ..SavedConfig = ^ApiKeys.Config
	Kill ^ApiKeys.Config
	Set ^ApiKeys.Config("Prefix") = "test"
	Return $$$OK
}

Method OnAfterOneTest(testname As %String) As %Status
{
	Kill ^ApiKeys.Config
	Merge ^ApiKeys.Config = ..SavedConfig

	Set today = +$ZTIMESTAMP
	Set ptr = 0
	While $LISTNEXT(..ClientIds, ptr, id) {
		Set rs = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID FROM ApiKeys_Issuer.Token WHERE Client = ?", id)
		While rs.%Next() {
			Kill ^ApiKeys.DenyCount(today, rs.ID)
		}
		&sql(DELETE FROM ApiKeys_Issuer.Event WHERE Client = :id)
		&sql(DELETE FROM ApiKeys_Issuer.Token WHERE Client = :id)
		&sql(DELETE FROM ApiKeys_Issuer.Client WHERE ID = :id)
	}
	Set ..ClientIds = ""
	Return $$$OK
}

}
