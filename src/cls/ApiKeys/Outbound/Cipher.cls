/// Encrypts outbound tokens with a master key kept outside the database.
/// Format: "v1:" + base64(IV(16) + AES-256-CBC(UTF-8 text) + HMAC-SHA256(IV + ciphertext)).
/// The master key is base64 of 32 random bytes in the environment variable APIKEYS_MASTER_KEY (setting KeyEnv)
Class ApiKeys.Outbound.Cipher
{

Parameter VERSION = "v1";

/// master: base64 master key; by default it is read from the environment variable
ClassMethod Encrypt(
	plain As %String,
	Output secret As %String,
	master As %String = "") As %Status
{
	Set secret = ""
	Set sc = ..Keys(master, .encKey, .macKey)
	Return:$$$ISERR(sc) sc

	Set iv = $SYSTEM.Encryption.GenCryptRand(16)
	Set data = iv_$SYSTEM.Encryption.AESCBCEncrypt($ZCONVERT(plain, "O", "UTF8"), encKey, iv)
	Set secret = ..#VERSION_":"_$SYSTEM.Encryption.Base64Encode(data_$SYSTEM.Encryption.HMACSHA(256, data, macKey), 1)
	Return $$$OK
}

/// master: base64 master key; by default it is read from the environment variable
ClassMethod Decrypt(
	secret As %String,
	Output plain As %String,
	master As %String = "") As %Status
{
	Set plain = ""
	Return:$PIECE(secret, ":")'=..#VERSION $$$ERROR($$$GeneralError, "Unsupported secret format")
	Set sc = ..Keys(master, .encKey, .macKey)
	Return:$$$ISERR(sc) sc

	Set raw = $SYSTEM.Encryption.Base64Decode($PIECE(secret, ":", 2))
	Set data = $EXTRACT(raw, 1, *-32)
	Return:$SYSTEM.Encryption.HMACSHA(256, data, macKey)'=$EXTRACT(raw, *-31, *) $$$ERROR($$$GeneralError, "Secret is corrupted or was encrypted with another master key")

	Set plain = $ZCONVERT($SYSTEM.Encryption.AESCBCDecrypt($EXTRACT(data, 17, *), encKey, $EXTRACT(data, 1, 16)), "I", "UTF8")
	Return $$$OK
}

/// Separate keys for encryption and MAC, derived from the master key
ClassMethod Keys(
	master As %String,
	Output encKey As %Binary,
	Output macKey As %Binary) As %Status [ Private ]
{
	Set (encKey, macKey) = ""
	Set env = $GET(^ApiKeys.Config("KeyEnv"), "APIKEYS_MASTER_KEY")
	Set key = $SELECT(master'="": master, 1: $ZSTRIP($SYSTEM.Util.GetEnviron(env), "<>WC"))
	Return:key="" $$$ERROR($$$GeneralError, $$$FormatText("Master key is not set: environment variable %1 is empty or missing in the IRIS instance environment", env))

	Set bytes = $SYSTEM.Encryption.Base64Decode(key)
	Return:$LENGTH(bytes)'=32 $$$ERROR($$$GeneralError, $$$FormatText("Master key must hold 32 random bytes, base64-encoded (environment variable %1)", env))

	Set encKey = $SYSTEM.Encryption.HMACSHA(256, "enc", bytes)
	Set macKey = $SYSTEM.Encryption.HMACSHA(256, "mac", bytes)
	Return $$$OK
}

}
