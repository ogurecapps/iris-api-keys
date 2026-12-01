/// Creates issuer test data and deletes it after each test.
/// Each test starts with ^ApiKeys.Config holding only Prefix = "test"; the original settings are restored afterwards.
Class ApiKeysTest.TestCase Extends %UnitTest.TestCase
{

Property ClientIds As %List;

Property SavedConfig [ MultiDimensional ];

ClassMethod Timestamp(days As %Integer = 0) As %TimeStamp [ CodeMode = expression ]
{
$system.SQL.Functions.DATEADD("dd", days, $zdatetime($ztimestamp, 3))
}

Method NewClient(disabled As %Boolean = 0) As ApiKeys.Issuer.Client
{
	set client = ##class(ApiKeys.Issuer.Client).%New()
	set client.Name = ..ClientName()
	set client.Disabled = disabled
	do $$$AssertStatusOK(client.%Save(), "Test client saved")
	do ..Track(client)
	return client
}

ClassMethod ClientName() As %String [ CodeMode = expression ]
{
"apikeys-test-"_$system.Util.CreateGUID()
}

/// Registers a client created outside NewClient for cleanup
Method Track(client As ApiKeys.Issuer.Client)
{
	set ..ClientIds = ..ClientIds_$listbuild(client.%Id())
}

Method NewToken(
	client As ApiKeys.Issuer.Client,
	scopes As %String = "test:read") As ApiKeys.Issuer.Token
{
	set tok = ##class(ApiKeys.Issuer.Token).%New()
	set tok.Client = client
	set tok.Name = "test"
	set tok.Scopes = scopes
	set tok.TokenHash = ##class(ApiKeys.Issuer.Service).Hash($system.Encryption.GenCryptRand(32))
	do $$$AssertStatusOK(tok.%Save(), "Test token saved")
	return tok
}

ClassMethod CountEvents(
	client As ApiKeys.Issuer.Client,
	kind As %String) As %Integer
{
	set clientId = client.%Id()
	&sql(SELECT COUNT(*) INTO :count FROM ApiKeys_Issuer.Event WHERE Client = :clientId AND Kind = :kind)
	return count
}

Method OnBeforeOneTest(testname As %String) As %Status
{
	kill ..SavedConfig
	merge ..SavedConfig = ^ApiKeys.Config
	kill ^ApiKeys.Config
	set ^ApiKeys.Config("Prefix") = "test"
	return $$$OK
}

Method OnAfterOneTest(testname As %String) As %Status
{
	kill ^ApiKeys.Config
	merge ^ApiKeys.Config = ..SavedConfig

	set today = +$ztimestamp
	set ptr = 0
	while $listnext(..ClientIds, ptr, id) {
		set rs = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID FROM ApiKeys_Issuer.Token WHERE Client = ?", id)
		while rs.%Next() {
			kill ^ApiKeys.DenyCount(today, rs.ID)
		}
		&sql(DELETE FROM ApiKeys_Issuer.Event WHERE Client = :id)
		&sql(DELETE FROM ApiKeys_Issuer.Token WHERE Client = :id)
		&sql(DELETE FROM ApiKeys_Issuer.Client WHERE ID = :id)
	}
	set ..ClientIds = ""
	return $$$OK
}

}
