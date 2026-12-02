/// The master key is passed explicitly: a test cannot set an environment variable of the IRIS instance
Class ApiKeysTest.Outbound.CredentialTest Extends ApiKeysTest.TestCase
{

Parameter TARGETPREFIX = "apikeys-test-";

Property Master As %String [ InitialExpression = {$SYSTEM.Encryption.Base64Encode($SYSTEM.Encryption.GenCryptRand(32), 1)} ];

Method TestStoreAndGet()
{
	Set target = ..Target()
	Set token = "acme_0123456789abcdef0123456789abcdef01234567"
	Do $$$AssertStatusOK(##class(ApiKeys.Outbound.Credential).Store(target, token, ..Master), "Token stored")

	Set cred = ##class(ApiKeys.Outbound.Credential).TargetIdxOpen(target)
	Do $$$AssertEquals($PIECE(cred.Secret, ":"), "v1", "Token is stored encrypted")
	Do $$$AssertNotTrue(cred.Secret[token, "Token itself is not stored")
	Do $$$AssertEquals(cred.Hint, "4567", "Hint is the end of the token")
	Do $$$AssertEquals(cred.SetBy, $USERNAME, "Who set the token is saved")

	Do $$$AssertStatusOK(##class(ApiKeys.Outbound.Credential).Get(target, .stored, ..Master), "Token read")
	Do $$$AssertEquals(stored, token, "The same token is returned")
}

Method TestStoreOverwrites()
{
	Set target = ..Target()
	Do ##class(ApiKeys.Outbound.Credential).Store(target, "acme_first", ..Master)
	Do $$$AssertStatusOK(##class(ApiKeys.Outbound.Credential).Store(target, "acme_second", ..Master), "Token replaced")

	&sql(SELECT COUNT(*) INTO :count FROM ApiKeys_Outbound.Credential WHERE Target = :target)
	Do $$$AssertEquals(count, 1, "One record per target")
	Do ##class(ApiKeys.Outbound.Credential).Get(target, .stored, ..Master)
	Do $$$AssertEquals(stored, "acme_second", "The new token is returned")
}

Method TestEmptyToken()
{
	Do $$$AssertStatusNotOK(##class(ApiKeys.Outbound.Credential).Store(..Target(), "", ..Master), "Empty token is rejected")
}

Method TestGetUnknown()
{
	Set target = ..Target()
	Set sc = ##class(ApiKeys.Outbound.Credential).Get(target, .token, ..Master)
	Do $$$AssertStatusNotOK(sc, "Unknown target fails")
	Do $$$AssertTrue($SYSTEM.Status.GetErrorText(sc)["Set("""_target_""")", "Error tells how to set the token")
	Do $$$AssertEquals(token, "", "Nothing is returned")
}

Method TestAuthorize()
{
	Set target = ..Target()
	Do ##class(ApiKeys.Outbound.Credential).Store(target, "acme_token", ..Master)
	Set req = ##class(%Net.HttpRequest).%New()
	Do $$$AssertStatusOK(##class(ApiKeys.Outbound.Credential).Authorize(target, req, ..Master), "Request authorized")
	Do $$$AssertEquals(req.GetHeader("Authorization"), "Bearer acme_token", "Bearer header is set")

	Set req = ##class(%Net.HttpRequest).%New()
	Do $$$AssertStatusNotOK(##class(ApiKeys.Outbound.Credential).Authorize(..Target(), req, ..Master), "Unknown target fails")
	Do $$$AssertEquals(req.GetHeader("Authorization"), "", "No header is set")
}

Method TestRemove()
{
	Set target = ..Target()
	Do ##class(ApiKeys.Outbound.Credential).Store(target, "acme_token", ..Master)
	Do $$$AssertStatusOK(##class(ApiKeys.Outbound.Credential).Remove(target), "Token removed")
	Do $$$AssertNotTrue(##class(ApiKeys.Outbound.Credential).TargetIdxExists(target), "Record is deleted")
	Do $$$AssertStatusOK(##class(ApiKeys.Outbound.Credential).Remove(target), "Removing a missing target is not an error")
}

ClassMethod Target() As %String [ CodeMode = expression ]
{
..#TARGETPREFIX_$SYSTEM.Util.CreateGUID()
}

Method OnAfterOneTest(testname As %String) As %Status
{
	Set prefix = ..#TARGETPREFIX
	&sql(DELETE FROM ApiKeys_Outbound.Credential WHERE Target %STARTSWITH :prefix)
	Return ##super(testname)
}

}
