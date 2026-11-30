/// A system that calls the API. Clients are never deleted, only disabled
Class ApiKeys.Issuer.Client Extends %Persistent
{

Property Name As %String(MAXLEN = 100) [ Required ];

Property Contact As %String(MAXLEN = 200);

Property Disabled As %Boolean [ InitialExpression = 0 ];

Property Created As %TimeStamp [ InitialExpression = {$ZDATETIME($ZTIMESTAMP, 3)} ];

Index NameIdx On Name [ Unique ];

Storage Default
{
<Data name="ClientDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Name</Value>
</Value>
<Value name="3">
<Value>Contact</Value>
</Value>
<Value name="4">
<Value>Disabled</Value>
</Value>
<Value name="5">
<Value>Created</Value>
</Value>
</Data>
<DataLocation>^ApiKeys.Issuer.ClientD</DataLocation>
<DefaultData>ClientDefaultData</DefaultData>
<IdLocation>^ApiKeys.Issuer.ClientD</IdLocation>
<IndexLocation>^ApiKeys.Issuer.ClientI</IndexLocation>
<StreamLocation>^ApiKeys.Issuer.ClientS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
