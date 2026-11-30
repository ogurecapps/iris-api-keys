/// Creates issuer test data and deletes it after each test
Class ApiKeysTest.TestCase Extends %UnitTest.TestCase
{

Property ClientIds As %List;

Property TokenIds As %List;

ClassMethod Timestamp(days As %Integer = 0) As %TimeStamp [ CodeMode = expression ]
{
$system.SQL.Functions.DATEADD("dd", days, $zdatetime($ztimestamp, 3))
}

Method NewClient(disabled As %Boolean = 0) As ApiKeys.Issuer.Client
{
	set client = ##class(ApiKeys.Issuer.Client).%New()
	set client.Name = "apikeys-test-"_$system.Util.CreateGUID()
	set client.Disabled = disabled
	do $$$AssertStatusOK(client.%Save(), "Test client saved")
	set ..ClientIds = ..ClientIds_$listbuild(client.%Id())
	return client
}

Method NewToken(
	client As ApiKeys.Issuer.Client,
	scopes As %String = "test:read") As ApiKeys.Issuer.Token
{
	set tok = ##class(ApiKeys.Issuer.Token).%New()
	set tok.Client = client
	set tok.Name = "test"
	set tok.Scopes = scopes
	set tok.TokenHash = $zconvert(##class(%xsd.hexBinary).LogicalToXSD($system.Encryption.GenCryptRand(32)), "L")
	do $$$AssertStatusOK(tok.%Save(), "Test token saved")
	set ..TokenIds = ..TokenIds_$listbuild(tok.%Id())
	return tok
}

Method OnAfterOneTest(testname As %String) As %Status
{
	set today = +$ztimestamp
	set ptr = 0
	while $listnext(..TokenIds, ptr, id) {
		kill ^ApiKeys.DenyCount(today, id)
	}
	set ptr = 0
	while $listnext(..ClientIds, ptr, id) {
		&sql(DELETE FROM ApiKeys_Issuer.Event WHERE Client = :id)
		&sql(DELETE FROM ApiKeys_Issuer.Token WHERE Client = :id)
		&sql(DELETE FROM ApiKeys_Issuer.Client WHERE ID = :id)
	}
	set (..ClientIds, ..TokenIds) = ""
	return $$$OK
}

}
