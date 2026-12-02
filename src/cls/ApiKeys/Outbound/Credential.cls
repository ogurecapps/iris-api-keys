/// Tokens that other systems issued to this one, encrypted with the master key (see ApiKeys.Outbound.Cipher).
/// A token is set by a person in the terminal: do ##class(ApiKeys.Outbound.Credential).Set("target")
Class ApiKeys.Outbound.Credential Extends %Persistent
{

/// Name of the system the token is for, chosen by the application
Property Target As %String(MAXLEN = 100) [ Required ];

Property Secret As %String(MAXLEN = 1000) [ Required ];

/// Last 4 characters of the token
Property Hint As %String(MAXLEN = 4);

Property SetAt As %TimeStamp;

Property SetBy As %String(MAXLEN = 100);

Index TargetIdx On Target [ Unique ];

/// Asks for the token without echoing it, so it gets into neither the shell history nor the process list
ClassMethod Set(target As %String) As %Status
{
	Write "Token for '"_target_"': "
	Use $PRINCIPAL:(:"+S")
	Read token
	Use $PRINCIPAL:(:"-S")
	Write !

	Set sc = ..Store(target, $ZSTRIP(token, "<>WC"))
	If $$$ISERR(sc) {
		Do $SYSTEM.Status.DisplayError(sc)
	} Else {
		Write "Saved, ends with ..."_$EXTRACT(token, *-3, *), !
	}
	Return sc
}

/// Saves the token for the target, replacing the previous one
ClassMethod Store(
	target As %String,
	token As %String,
	master As %String = "") As %Status
{
	Return:token="" $$$ERROR($$$GeneralError, "Empty token")
	Set sc = ##class(ApiKeys.Outbound.Cipher).Encrypt(token, .secret, master)
	Return:$$$ISERR(sc) sc

	Set cred = $SELECT(..TargetIdxExists(target, .id): ..%OpenId(id), 1: ..%New())
	Set cred.Target = target
	Set cred.Secret = secret
	Set cred.Hint = $EXTRACT(token, *-3, *)
	Set cred.SetAt = $ZDATETIME($ZTIMESTAMP, 3)
	Set cred.SetBy = $USERNAME
	Return cred.%Save()
}

ClassMethod Get(
	target As %String,
	Output token As %String,
	master As %String = "") As %Status
{
	Set token = ""
	Set cred = ..TargetIdxOpen(target)
	Return:'$ISOBJECT(cred) $$$ERROR($$$GeneralError, $$$FormatText("No token for '%1'. Run: do ##class(%2).Set(""%1"")", target, ..%ClassName(1)))
	Return ##class(ApiKeys.Outbound.Cipher).Decrypt(cred.Secret, .token, master)
}

/// Adds Authorization: Bearer with the target's token to the request
ClassMethod Authorize(
	target As %String,
	req As %Net.HttpRequest,
	master As %String = "") As %Status
{
	Set sc = ..Get(target, .token, master)
	Return:$$$ISERR(sc) sc
	Do req.SetHeader("Authorization", "Bearer "_token)
	Return $$$OK
}

/// Prints the stored tokens to the terminal, without the tokens themselves
ClassMethod List()
{
	Set rs = ##class(%SQL.Statement).%ExecDirect(, "SELECT Target, Hint, SetAt, SetBy FROM ApiKeys_Outbound.Credential ORDER BY Target")
	$$$ThrowSQLIfError(rs.%SQLCODE, rs.%Message)
	While rs.%Next() {
		Write rs.Target, ?30, "..."_rs.Hint, ?40, rs.SetAt, ?62, rs.SetBy, !
	}
}

ClassMethod Remove(target As %String) As %Status
{
	Return:'..TargetIdxExists(target, .id) $$$OK
	Return ..%DeleteId(id)
}

Storage Default
{
<Data name="CredentialDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Target</Value>
</Value>
<Value name="3">
<Value>Secret</Value>
</Value>
<Value name="4">
<Value>Hint</Value>
</Value>
<Value name="5">
<Value>SetAt</Value>
</Value>
<Value name="6">
<Value>SetBy</Value>
</Value>
</Data>
<DataLocation>^ApiKeys.Outbound.CredentialD</DataLocation>
<DefaultData>CredentialDefaultData</DefaultData>
<IdLocation>^ApiKeys.Outbound.CredentialD</IdLocation>
<IndexLocation>^ApiKeys.Outbound.CredentialI</IndexLocation>
<StreamLocation>^ApiKeys.Outbound.CredentialS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
