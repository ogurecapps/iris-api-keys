Class ApiKeysTest.Issuer.ServiceTest Extends ApiKeysTest.TestCase
{

Method TestHash()
{
	Do $$$AssertEquals(##class(ApiKeys.Issuer.Service).Hash("abc"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", "SHA-256 in lowercase hex")
}

Method TestCreateClient()
{
	Set name = ..ClientName()
	Do $$$AssertStatusOK(##class(ApiKeys.Issuer.Service).CreateClient(name, "ops@example.com", "admin", .client), "Client created")
	Do ..Track(client)
	Do $$$AssertEquals(client.Name, name, "Name is stored")
	Do $$$AssertNotTrue(client.Disabled, "New client is enabled")
	Do $$$AssertEquals(..CountEvents(client, "client"), 1, "Client creation is logged")

	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Service).CreateClient(name, "", "admin", .dup), "Client name is unique")
	Do $$$AssertEquals($TLEVEL, 0, "No transaction is left open")
}

/// The event cannot be saved with an actor longer than Event.Actor allows, while the client itself can
Method TestCreateClientRollback()
{
	Set name = ..ClientName()
	Set sc = ##class(ApiKeys.Issuer.Service).CreateClient(name, "", $TRANSLATE($JUSTIFY("", 101), " ", "a"), .client)
	Do:$ISOBJECT(client) ..Track(client)
	Do $$$AssertStatusNotOK(sc, "Client without an audit event is not created")
	Do $$$AssertEquals(client, "", "No client object on error")
	Do $$$AssertNotTrue(##class(ApiKeys.Issuer.Client).NameIdxExists(name), "Client save is rolled back")
	Do $$$AssertEquals($TLEVEL, 0, "No transaction is left open")
}

Method TestIssue()
{
	Set client = ..NewClient()
	Set sc = ##class(ApiKeys.Issuer.Service).Issue(client, "main", $LISTBUILD("test:read", "test:write"), 30, "admin", .token, .tok)
	Do $$$AssertStatusOK(sc, "Token issued")
	Do $$$AssertTrue($MATCH(token, "test_[0-9a-f]{40}"), "Token is the prefix and 40 hex digits")

	Set id = tok.%Id()
	&sql(SELECT TokenHash, Hint, Scopes, CreatedBy, ExpiresAt INTO :hash, :hint, :scopes, :createdBy, :expiresAt FROM ApiKeys_Issuer.Token WHERE ID = :id)
	Do $$$AssertEquals(hash, ##class(ApiKeys.Issuer.Service).Hash(token), "Hash of the token is stored")
	Do $$$AssertNotEquals(hash, token, "The token itself is not stored")
	Do $$$AssertEquals(hint, $EXTRACT(token, *-3, *), "Hint is the last 4 characters")
	Do $$$AssertEquals(scopes, "test:read test:write", "Scopes are space-separated")
	Do $$$AssertEquals(createdBy, "admin", "Actor is stored")
	Do $$$AssertEquals($PIECE(expiresAt, " "), $ZDATE(+$ZTIMESTAMP + 30, 3), "Token expires in 30 days")
	Do $$$AssertEquals(..CountEvents(client, "issue"), 1, "Issue is logged")

	Do ##class(ApiKeys.Issuer.Service).Issue(client, "second", $LISTBUILD("test:read"), 30, "admin", .second)
	Do $$$AssertNotEquals(second, token, "Every token is unique")
}

Method TestIssueRejected()
{
	Set client = ..NewClient()
	Set sc = ##class(ApiKeys.Issuer.Service).Issue(client, "t", $LISTBUILD("test:admin"), 30, "admin", .token, .tok)
	Do $$$AssertStatusNotOK(sc, "Unknown scope is rejected")
	Do $$$AssertEquals(token, "", "No token on error")
	Do $$$AssertEquals(tok, "", "No token object on error")
	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Service).Issue(client, "t", "", 30, "admin", .token), "Empty scope list is rejected")
	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Service).Issue(client, "t", $LISTBUILD("test:read test:write"), 30, "admin", .token), "Two scopes in one name are rejected")

	Kill ^ApiKeys.Config("Prefix")
	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Service).Issue(client, "t", $LISTBUILD("test:read"), 30, "admin", .token), "Prefix is required")
	Set ^ApiKeys.Config("Prefix") = "test"

	Set disabled = ..NewClient(1)
	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Service).Issue(disabled, "t", $LISTBUILD("test:read"), 30, "admin", .token), "Disabled client gets no tokens")
	Do $$$AssertEquals(..CountEvents(client, "issue") + ..CountEvents(disabled, "issue"), 0, "Rejected issue is not logged")
}

Method TestIssueLimit()
{
	Set ^ApiKeys.Config("MaxTokensPerClient") = 2
	Set client = ..NewClient()
	Do $$$AssertStatusOK(##class(ApiKeys.Issuer.Service).Issue(client, "t1", $LISTBUILD("test:read"), 30, "admin", , .first), "First token issued")
	Do $$$AssertStatusOK(##class(ApiKeys.Issuer.Service).Issue(client, "t2", $LISTBUILD("test:read"), 30, "admin"), "Second token issued")
	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Service).Issue(client, "t3", $LISTBUILD("test:read"), 30, "admin"), "Third active token is over the limit")

	Do ##class(ApiKeys.Issuer.Service).Revoke(first.%Id(), "admin")
	Do $$$AssertStatusOK(##class(ApiKeys.Issuer.Service).Issue(client, "t3", $LISTBUILD("test:read"), 30, "admin"), "Revoked token frees a slot")
}

Method TestCheckDays()
{
	Do $$$AssertStatusOK(##class(ApiKeys.Issuer.Service).CheckDays(1), "1 day is allowed")
	Do $$$AssertStatusOK(##class(ApiKeys.Issuer.Service).CheckDays(365), "Default MaxDays is allowed")
	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Service).CheckDays(366), "Over default MaxDays is rejected")
	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Service).CheckDays(-1), "Negative lifetime is rejected")
	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Service).CheckDays(0), "No expiry is rejected by default")
	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Service).CheckDays(1.5), "Fraction is rejected")
	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Service).CheckDays("5abc"), "Text after the number is rejected")

	Set ^ApiKeys.Config("MaxDays") = 30
	Do $$$AssertStatusOK(##class(ApiKeys.Issuer.Service).CheckDays(30), "MaxDays itself is allowed")
	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Service).CheckDays(31), "Over MaxDays is rejected")

	Set ^ApiKeys.Config("AllowNoExpiry") = 1
	Do $$$AssertStatusOK(##class(ApiKeys.Issuer.Service).CheckDays(0), "No expiry is allowed with AllowNoExpiry")
	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Service).CheckDays(""), "Empty lifetime is not read as no expiry")
	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Service).CheckDays("abc"), "Text is not read as no expiry")
	Do ##class(ApiKeys.Issuer.Service).Issue(..NewClient(), "t", $LISTBUILD("test:read"), 0, "admin", , .tok)
	Do $$$AssertEquals(tok.ExpiresAt, "", "Token without expiry has empty ExpiresAt")
}

Method TestRevoke()
{
	Set client = ..NewClient()
	Do ##class(ApiKeys.Issuer.Service).Issue(client, "t", $LISTBUILD("test:read"), 30, "admin", , .tok)
	Set id = tok.%Id()

	Do $$$AssertStatusOK(##class(ApiKeys.Issuer.Service).Revoke(id, "admin"), "Token revoked")
	&sql(SELECT RevokedAt, RevokedBy INTO :revokedAt, :revokedBy FROM ApiKeys_Issuer.Token WHERE ID = :id)
	Do $$$AssertNotEquals(revokedAt, "", "RevokedAt is set")
	Do $$$AssertEquals(revokedBy, "admin", "RevokedBy is set")

	Do $$$AssertStatusOK(##class(ApiKeys.Issuer.Service).Revoke(id, "other"), "Repeated revoke succeeds")
	&sql(SELECT RevokedBy INTO :revokedBy FROM ApiKeys_Issuer.Token WHERE ID = :id)
	Do $$$AssertEquals(revokedBy, "admin", "Repeated revoke changes nothing")
	Do $$$AssertEquals(..CountEvents(client, "revoke"), 1, "Revoke is logged once")

	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Service).Revoke(-1, "admin"), "Unknown token id is an error")
	Do $$$AssertEquals($TLEVEL, 0, "No transaction is left open")
}

Method TestFindActive()
{
	Set client = ..NewClient()
	Do ##class(ApiKeys.Issuer.Service).Issue(client, "t", $LISTBUILD("test:read"), 30, "admin", .token, .tok)
	Set id = tok.%Id()
	Kill tok

	Do $$$AssertStatusOK(##class(ApiKeys.Issuer.Service).FindActive(token, .found), "Active token is found")
	Do $$$AssertEquals(found.%Id(), id, "The issued token is returned")
	&sql(SELECT LastUsed INTO :lastUsed FROM ApiKeys_Issuer.Token WHERE ID = :id)
	Do $$$AssertEquals(lastUsed, +$ZTIMESTAMP, "LastUsed is set")
	Kill found

	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Service).FindActive(token_"0", .found), "Unknown token is not found")
	Do $$$AssertEquals(found, "", "No object for unknown token")

	Set past = ..Timestamp(-1)
	&sql(UPDATE ApiKeys_Issuer.Token SET ExpiresAt = :past WHERE ID = :id)
	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Service).FindActive(token, .found), "Expired token is rejected")
	Do $$$AssertEquals(found, "", "No object for expired token")
	Do $$$AssertEquals(..CountEvents(client, "deny"), 1, "Denial is logged")

	&sql(UPDATE ApiKeys_Issuer.Token SET ExpiresAt = NULL WHERE ID = :id)
	Do ##class(ApiKeys.Issuer.Service).Revoke(id, "admin")
	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Service).FindActive(token, .found), "Revoked token is rejected")
	Kill found

	Do ##class(ApiKeys.Issuer.Service).Issue(client, "t2", $LISTBUILD("test:read"), 30, "admin", .token2)
	Set client.Disabled = 1
	Do client.%Save()
	Do $$$AssertStatusNotOK(##class(ApiKeys.Issuer.Service).FindActive(token2, .found), "Token of a disabled client is rejected")
}

Method TestLists()
{
	Set client = ..NewClient()
	Set clientId = client.%Id()
	Do ##class(ApiKeys.Issuer.Service).Issue(client, "t", $LISTBUILD("test:read", "test:write"), 30, "admin", .token, .tok)
	Set tokId = tok.%Id()
	Do ##class(ApiKeys.Issuer.Service).Revoke(tokId, "admin")

	Set found = 0
	Set iter = ##class(ApiKeys.Issuer.Service).ListClients().%GetIterator()
	While iter.%GetNext(, .item) {
		Set:item.id=clientId found = 1
	}
	Do $$$AssertTrue(found, "Client is in the client list")

	Set tokens = ##class(ApiKeys.Issuer.Service).ListTokens(clientId)
	Do $$$AssertEquals(tokens.%Size(), 1, "Revoked token stays in the list")
	Set item = tokens.%Get(0)
	Do $$$AssertEquals(item.id, tokId, "Token id")
	Do $$$AssertEquals(item.hint, $EXTRACT(token, *-3, *), "Token hint")
	Do $$$AssertEquals(item.scopes.%ToJSON(), "[""test:read"",""test:write""]", "Scopes are an array")
	Do $$$AssertTrue($MATCH(item.revokedAt, "\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?Z"), "Revocation time is ISO 8601 in UTC")
	Do $$$AssertEquals(item.lastUsed, "", "Unused token has no LastUsed")
	Do $$$AssertEquals(item.%GetTypeOf("active"), "boolean", "active is a JSON boolean")
	Do $$$AssertNotTrue(item.active, "Revoked token is inactive")
	Do $$$AssertNotTrue(item.%ToJSON()[##class(ApiKeys.Issuer.Service).Hash(token), "Hash is not returned")

	Set events = ##class(ApiKeys.Issuer.Service).ListEvents(clientId)
	Do $$$AssertEquals(events.%Size(), 2, "Issue and revoke are in the log")
	Do $$$AssertEquals(events.%Get(0).kind, "revoke", "Newest event comes first")
	Do $$$AssertEquals(events.%Get(0).tokenId, tokId, "Event refers to the token")
}

}
