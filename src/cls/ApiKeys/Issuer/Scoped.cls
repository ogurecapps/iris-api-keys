/// Mixin for REST classes: declares the scope that the API requires and checks it at compile time.
/// Every subclass that defines its own UrlMap must set SCOPE to a scope from the registry, otherwise it does not compile.
Class ApiKeys.Issuer.Scoped [ DependsOn = ApiKeys.Issuer.ScopeRegistry ]
{

/// A scope for every route of the class, or "@method": each route method starts with $$$RequireScope
Parameter SCOPE As STRING;

Parameter BYMETHOD = "@method";

ClassMethod RequiredScope() As %String [ CodeMode = expression ]
{
$SELECT(..#SCOPE=..#BYMETHOD: "", 1: ..#SCOPE)
}

ClassMethod CheckScopes() As %Status [ CodeMode = objectgenerator, Internal ]
{
	#; Checked here and not only in Validate: while Scoped itself compiles, Validate is not compiled yet
	Return:'##class(%Dictionary.XDataDefinition).%ExistsId(%class.Name_"||UrlMap") $$$OK
	Return ##class(ApiKeys.Issuer.Scoped).Validate(%class.Name, $GET(%parameter("SCOPE")))
}

ClassMethod Validate(
	className As %String,
	scope As %String) As %Status
{
	Return:'##class(%Dictionary.XDataDefinition).%ExistsId(className_"||UrlMap") $$$OK
	Return:scope="" $$$ERROR($$$GeneralError, $$$FormatText("%1: parameter SCOPE is required", className))
	Return:scope=..#BYMETHOD $$$ERROR($$$GeneralError, $$$FormatText("%1: SCOPE = ""%2"" is not supported yet", className, scope))

	Set known = ##class(ApiKeys.Issuer.ScopeRegistry).All()
	Return:'known.%IsDefined(scope) $$$ERROR($$$GeneralError, $$$FormatText("%1: scope '%2' is not declared in the scope registry", className, scope))
	Return $$$OK
}

}
