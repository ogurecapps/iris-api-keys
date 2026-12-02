/// The master key is passed explicitly: a test cannot set an environment variable of the IRIS instance
Class ApiKeysTest.Outbound.CipherTest Extends ApiKeysTest.TestCase
{

Method TestRoundTrip()
{
	Set master = ..NewKey()
	Set plain = "acme_0123456789abcdef токен"
	Do $$$AssertStatusOK(##class(ApiKeys.Outbound.Cipher).Encrypt(plain, .secret, master), "Encrypted")
	Do $$$AssertEquals($PIECE(secret, ":"), "v1", "Secret has the format version")
	Do $$$AssertNotTrue(secret[plain, "Secret does not contain the text")
	Do $$$AssertStatusOK(##class(ApiKeys.Outbound.Cipher).Decrypt(secret, .decrypted, master), "Decrypted")
	Do $$$AssertEquals(decrypted, plain, "Non-ASCII text survives the round trip")

	Do ##class(ApiKeys.Outbound.Cipher).Encrypt(plain, .again, master)
	Do $$$AssertNotEquals(again, secret, "Every encryption uses a new IV")
}

Method TestMissingKey()
{
	Set ^ApiKeys.Config("KeyEnv") = "APIKEYS_TEST_MISSING_KEY"
	Set sc = ##class(ApiKeys.Outbound.Cipher).Encrypt("x", .secret)
	Do $$$AssertStatusNotOK(sc, "No master key, no encryption")
	Do $$$AssertTrue($SYSTEM.Status.GetErrorText(sc)["APIKEYS_TEST_MISSING_KEY", "Error names the variable")
	Do $$$AssertEquals(secret, "", "Nothing is returned")
}

Method TestWrongKeyLength()
{
	Set sc = ##class(ApiKeys.Outbound.Cipher).Encrypt("x", .secret, $SYSTEM.Encryption.Base64Encode($SYSTEM.Encryption.GenCryptRand(16), 1))
	Do $$$AssertStatusNotOK(sc, "Key of 16 bytes is rejected")
	Do $$$AssertTrue($SYSTEM.Status.GetErrorText(sc)["32 random bytes", "Error explains the key format")
}

Method TestOtherKey()
{
	Do ##class(ApiKeys.Outbound.Cipher).Encrypt("secret token", .secret, ..NewKey())
	Set sc = ##class(ApiKeys.Outbound.Cipher).Decrypt(secret, .plain, ..NewKey())
	Do $$$AssertStatusNotOK(sc, "Another master key fails the MAC check")
	Do $$$AssertTrue($SYSTEM.Status.GetErrorText(sc)["another master key", "Error suggests another key")
	Do $$$AssertEquals(plain, "", "Nothing is returned")
}

Method TestTampered()
{
	Set master = ..NewKey()
	Do ##class(ApiKeys.Outbound.Cipher).Encrypt("secret token", .secret, master)
	Set raw = $SYSTEM.Encryption.Base64Decode($PIECE(secret, ":", 2))
	Set $EXTRACT(raw, 20) = $CHAR($ASCII(raw, 20)+1#256)
	Set sc = ##class(ApiKeys.Outbound.Cipher).Decrypt("v1:"_$SYSTEM.Encryption.Base64Encode(raw, 1), .plain, master)
	Do $$$AssertStatusNotOK(sc, "Changed byte fails the MAC check")
	Do $$$AssertEquals(plain, "", "Nothing is returned")
}

Method TestUnsupportedFormat()
{
	Do $$$AssertStatusNotOK(##class(ApiKeys.Outbound.Cipher).Decrypt("v2:AAAA", .plain, ..NewKey()), "Unknown format version is rejected")
}

ClassMethod NewKey() As %String [ CodeMode = expression ]
{
$SYSTEM.Encryption.Base64Encode($SYSTEM.Encryption.GenCryptRand(32), 1)
}

}
