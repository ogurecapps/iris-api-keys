/// Audit log: issue, revoke, client changes, denials
Class ApiKeys.Issuer.Event Extends %Persistent
{

Property Created As %TimeStamp [ InitialExpression = {$ZDATETIME($ZTIMESTAMP, 3)} ];

Property Kind As %String(VALUELIST = ",client,issue,revoke,deny") [ Required ];

Property Client As ApiKeys.Issuer.Client;

Property Token As ApiKeys.Issuer.Token;

Property Actor As %String(MAXLEN = 100);

Property Detail As %String(MAXLEN = 1000);

Index ClientCreatedIdx On (Client, Created);

ClassMethod Log(
	kind As %String,
	client As ApiKeys.Issuer.Client,
	token As ApiKeys.Issuer.Token = "",
	actor As %String = "",
	detail As %String = "") As %Status
{
	Set event = ..%New()
	Set event.Kind = kind
	Set event.Client = client
	Set event.Token = token
	Set event.Actor = actor
	Set event.Detail = detail
	Return event.%Save()
}

/// Best effort: a failed save does not change the denial itself
ClassMethod Deny(
	token As ApiKeys.Issuer.Token,
	reason As %String)
{
	Return:'$ISOBJECT(token)
	Return:$INCREMENT(^ApiKeys.DenyCount(+$ZTIMESTAMP, token.%Id(), reason))>1
	Do ..Log("deny", token.Client, token, , reason)
}

Storage Default
{
<Data name="EventDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Created</Value>
</Value>
<Value name="3">
<Value>Kind</Value>
</Value>
<Value name="4">
<Value>Client</Value>
</Value>
<Value name="5">
<Value>Token</Value>
</Value>
<Value name="6">
<Value>Actor</Value>
</Value>
<Value name="7">
<Value>Detail</Value>
</Value>
</Data>
<DataLocation>^ApiKeys.Issuer.EventD</DataLocation>
<DefaultData>EventDefaultData</DefaultData>
<IdLocation>^ApiKeys.Issuer.EventD</IdLocation>
<IndexLocation>^ApiKeys.Issuer.EventI</IndexLocation>
<StreamLocation>^ApiKeys.Issuer.EventS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
