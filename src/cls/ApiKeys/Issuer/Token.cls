/// A bearer token issued to a client. Only the SHA-256 hash of the token is stored
Class ApiKeys.Issuer.Token Extends %Persistent
{

Property Client As ApiKeys.Issuer.Client [ Required ];

Property Name As %String(MAXLEN = 100) [ Required ];

Property TokenHash As %String(MAXLEN = 64) [ Required ];

Property Hint As %String(MAXLEN = 4);

/// Space-separated, as in OAuth 2.0
Property Scopes As %String(MAXLEN = 1000) [ Required ];

Property Created As %TimeStamp [ InitialExpression = {$ZDATETIME($ZTIMESTAMP, 3)} ];

Property CreatedBy As %String(MAXLEN = 100);

/// Empty means the token never expires
Property ExpiresAt As %TimeStamp;

Property RevokedAt As %TimeStamp;

Property RevokedBy As %String(MAXLEN = 100);

/// Updated at most once a day
Property LastUsed As %Date;

Index TokenHashIdx On TokenHash [ Unique ];

Index ClientIdx On Client;

ForeignKey ClientFK(Client) References ApiKeys.Issuer.Client();

Method IsActive() As %Boolean
{
	Return:..RevokedAt'="" 0
	Return:..Client.Disabled 0
	Return (..ExpiresAt = "") || (..ExpiresAt ] $ZDATETIME($ZTIMESTAMP, 3))
}

Method Allows(scope As %String) As %Boolean [ CodeMode = expression ]
{
$LISTFIND($LISTFROMSTRING(..Scopes, " "), scope)>0
}

Method Touch()
{
	Set id = ..%Id()
	Set today = +$ZTIMESTAMP
	&sql(UPDATE ApiKeys_Issuer.Token SET LastUsed = :today WHERE ID = :id AND (LastUsed IS NULL OR LastUsed < :today))
	Do:SQLCODE<0 ##class(%Exception.SQL).CreateFromSQLCODE(SQLCODE, $GET(%msg)).Log()
}

Storage Default
{
<Data name="TokenDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Client</Value>
</Value>
<Value name="3">
<Value>Name</Value>
</Value>
<Value name="4">
<Value>TokenHash</Value>
</Value>
<Value name="5">
<Value>Hint</Value>
</Value>
<Value name="6">
<Value>Scopes</Value>
</Value>
<Value name="7">
<Value>Created</Value>
</Value>
<Value name="8">
<Value>CreatedBy</Value>
</Value>
<Value name="9">
<Value>ExpiresAt</Value>
</Value>
<Value name="10">
<Value>RevokedAt</Value>
</Value>
<Value name="11">
<Value>RevokedBy</Value>
</Value>
<Value name="12">
<Value>LastUsed</Value>
</Value>
</Data>
<DataLocation>^ApiKeys.Issuer.TokenD</DataLocation>
<DefaultData>TokenDefaultData</DefaultData>
<IdLocation>^ApiKeys.Issuer.TokenD</IdLocation>
<IndexLocation>^ApiKeys.Issuer.TokenI</IndexLocation>
<StreamLocation>^ApiKeys.Issuer.TokenS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
