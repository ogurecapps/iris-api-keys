/// Base class for an integration API whose routes all require a bearer token.
/// The web application must have AutheEnabled = 64 (Unauthenticated): the module authenticates the request,
/// and IRIS password authentication would take the Authorization header for itself.
/// Such a request runs as UnknownUser, so the web application needs an application role with READ on the namespace's
/// database resource (for example MatchRoles = ":%DB_USER")
/// A subclass that overrides OnPreDispatch must call ##super() and respect pContinue.
Class ApiKeys.Issuer.REST Extends (%CSP.REST, ApiKeys.Issuer.Scoped) [ DependsOn = ApiKeys.Issuer.Scoped ]
{

Parameter CONTENTTYPE = "application/json";

Parameter CHARSET = "UTF-8";

Parameter UseSession = 0;

ClassMethod OnPreDispatch(
	pUrl As %String,
	pMethod As %String,
	ByRef pContinue As %Boolean) As %Status
{
	Set pContinue = ##class(ApiKeys.Issuer.Auth).Authorize(..RequiredScope(pUrl, pMethod))
	Return $$$OK
}

}
