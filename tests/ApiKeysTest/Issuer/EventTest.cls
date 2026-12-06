Class ApiKeysTest.Issuer.EventTest Extends ApiKeysTest.TestCase
{

Method TestLog()
{
	Set client = ..NewClient()
	Set tok = ..NewToken(client)
	Do $$$AssertStatusOK(##class(ApiKeys.Issuer.Event).Log("issue", client, tok, "admin@example.com", "test:read"), "Event saved")

	Set clientId = client.%Id()
	&sql(SELECT Kind, Token, Actor, Detail INTO :kind, :tokenId, :actor, :detail FROM ApiKeys_Issuer.Event WHERE Client = :clientId)
	Do $$$AssertEquals(kind, "issue", "Kind is stored")
	Do $$$AssertEquals(tokenId, tok.%Id(), "Token is stored")
	Do $$$AssertEquals(actor, "admin@example.com", "Actor is stored")
	Do $$$AssertEquals(detail, "test:read", "Detail is stored")

	Do $$$AssertStatusOK(##class(ApiKeys.Issuer.Event).Log("issue", client, tok, , $TRANSLATE($JUSTIFY("", 1000), " ", "s")), "Detail holds a scope list as long as Token.Scopes")
	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Event).Log("unknown", client), "Failed save is returned")
}

Method TestDenyOncePerDay()
{
	Set tok = ..NewToken(..NewClient())
	Do ##class(ApiKeys.Issuer.Event).Deny(tok, "inactive")
	Do ##class(ApiKeys.Issuer.Event).Deny(tok, "inactive")
	Do $$$AssertEquals(..Denials(tok.%Id()), 1, "Repeated denial with the same reason is logged once")

	Do ##class(ApiKeys.Issuer.Event).Deny(tok, "scope points:write")
	Do $$$AssertEquals(..Denials(tok.%Id()), 2, "Denial with another reason is logged separately")
}

Method TestDenyUnknownToken()
{
	Set before = ..AllDenials()
	Do ##class(ApiKeys.Issuer.Event).Deny("", "inactive")
	Do $$$AssertEquals(..AllDenials(), before, "Denial without a token is not logged")
}

ClassMethod AllDenials() As %Integer
{
	&sql(SELECT COUNT(*) INTO :count FROM ApiKeys_Issuer.Event WHERE Kind = 'deny')
	Return count
}

ClassMethod Denials(tokenId As %Integer) As %Integer
{
	&sql(SELECT COUNT(*) INTO :count FROM ApiKeys_Issuer.Event WHERE Kind = 'deny' AND Token = :tokenId)
	Return count
}

}
