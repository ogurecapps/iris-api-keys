Class ApiKeysTest.Issuer.TokenTest Extends ApiKeysTest.TestCase
{

Method TestIsActive()
{
	set tok = ##class(ApiKeys.Issuer.Token).%New()
	set tok.Client = ##class(ApiKeys.Issuer.Client).%New()
	do $$$AssertTrue(tok.IsActive(), "Token without expiry is active")

	set tok.ExpiresAt = ..Timestamp(1)
	do $$$AssertTrue(tok.IsActive(), "Token expiring tomorrow is active")

	set tok.ExpiresAt = ..Timestamp(-1)
	do $$$AssertNotTrue(tok.IsActive(), "Expired token is inactive")

	set tok.ExpiresAt = ""
	set tok.RevokedAt = ..Timestamp()
	do $$$AssertNotTrue(tok.IsActive(), "Revoked token is inactive")

	set tok.RevokedAt = ""
	set tok.Client.Disabled = 1
	do $$$AssertNotTrue(tok.IsActive(), "Token of a disabled client is inactive")
}

Method TestAllows()
{
	set tok = ##class(ApiKeys.Issuer.Token).%New()
	set tok.Scopes = "points:read events:write"
	do $$$AssertTrue(tok.Allows("points:read"), "First scope is allowed")
	do $$$AssertTrue(tok.Allows("events:write"), "Second scope is allowed")
	do $$$AssertNotTrue(tok.Allows("points:write"), "Scope not in the list is denied")
	do $$$AssertNotTrue(tok.Allows("points"), "Scope prefix is denied")
	do $$$AssertNotTrue(tok.Allows(""), "Empty scope is denied")
	do $$$AssertNotTrue(tok.Allows("points:read events:write"), "The whole list is not a scope")
}

Method TestTouch()
{
	set tok = ..NewToken(..NewClient())
	set id = tok.%Id()
	set today = +$ztimestamp

	do tok.Touch()
	do $$$AssertEquals(..LastUsed(id), today, "First use sets LastUsed to today")

	set yesterday = today - 1
	&sql(UPDATE ApiKeys_Issuer.Token SET LastUsed = :yesterday WHERE ID = :id)
	do tok.Touch()
	do $$$AssertEquals(..LastUsed(id), today, "Use on the next day moves LastUsed to today")

	set revokedAt = ..Timestamp()
	&sql(UPDATE ApiKeys_Issuer.Token SET RevokedAt = :revokedAt, LastUsed = NULL WHERE ID = :id)
	do tok.Touch()
	&sql(SELECT RevokedAt INTO :stored FROM ApiKeys_Issuer.Token WHERE ID = :id)
	do $$$AssertEquals(stored, revokedAt, "Touch keeps RevokedAt set after the object was opened")
}

ClassMethod LastUsed(id As %Integer) As %Date
{
	&sql(SELECT LastUsed INTO :lastUsed FROM ApiKeys_Issuer.Token WHERE ID = :id)
	return lastUsed
}

}
