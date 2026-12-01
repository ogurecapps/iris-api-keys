/// Mixin for REST classes: declares the scope that the API requires and checks it at compile time.
/// Every subclass that defines its own UrlMap must set SCOPE to a scope from the registry, otherwise it does not compile.
/// With SCOPE = "@method" the source of every route method must contain $$$RequireScope("...") with a scope from the registry.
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
	Return:'##class(%Dictionary.XDataDefinition).%ExistsId(%class.Name_"||UrlMap") $$$OK
	Return ##class(ApiKeys.Issuer.Scoped).Validate(%class.Name, $GET(%parameter("SCOPE")))
}

/// scopes("GET /members") = "members:read", filled in @method mode
ClassMethod Validate(
	className As %String,
	scope As %String,
	Output scopes) As %Status
{
	Kill scopes
	Return:'##class(%Dictionary.XDataDefinition).%ExistsId(className_"||UrlMap") $$$OK
	Return:scope="" $$$ERROR($$$GeneralError, $$$FormatText("%1: parameter SCOPE is required", className))

	Set known = ##class(ApiKeys.Issuer.ScopeRegistry).All()
	If scope'=..#BYMETHOD {
		Return:'known.%IsDefined(scope) $$$ERROR($$$GeneralError, $$$FormatText("%1: scope '%2' is not declared in the scope registry", className, scope))
		Return $$$OK
	}

	Set sc = ..Routes(className, .routes)
	Return:$$$ISERR(sc) sc
	Set route = ""
	For {
		Set route = $ORDER(routes(route), 1, call)
		Quit:route=""
		Set sc = ..MethodScope(className, call, .methodScope)
		Return:$$$ISERR(sc) sc
		Return:methodScope="" $$$ERROR($$$GeneralError, $$$FormatText("%1: route %2 (%3) has no RequireScope macro with a literal scope", className, route, call))
		Return:'known.%IsDefined(methodScope) $$$ERROR($$$GeneralError, $$$FormatText("%1: route %2 (%3) requires scope '%4' that is not declared in the scope registry", className, route, call, methodScope))
		Set scopes(route) = methodScope
	}
	Return $$$OK
}

/// routes("GET /members") = "Demo.Controller:GetMembers". Map Forward entries are skipped: the forwarded class has its own check
ClassMethod Routes(
	className As %String,
	Output routes) As %Status [ Private ]
{
	Kill routes
	Set xdata = ##class(%Dictionary.XDataDefinition).%OpenId(className_"||UrlMap")
	Set sc = ##class(%XML.TextReader).ParseStream(xdata.Data, .reader)
	Return:$$$ISERR(sc) sc

	While reader.Read() {
		Continue:(reader.NodeType '= "element")||(reader.LocalName '= "Route")
		Do reader.MoveToAttributeName("Url")
		Set url = reader.Value
		Do reader.MoveToAttributeName("Method")
		Set route = $ZCONVERT(reader.Value, "U")_" "_url
		Do reader.MoveToAttributeName("Call")
		Set routes(route) = reader.Value
	}
	Return $$$OK
}

/// The scope of the first $$$RequireScope("...") in the source of the route method, "" when there is none
ClassMethod MethodScope(
	className As %String,
	call As %String,
	Output scope As %String) As %Status [ Private ]
{
	Set scope = ""
	Set cls = $SELECT(call[":": $PIECE(call, ":"), 1: className)
	Set method = $PIECE(call, ":", *)
	Set def = ##class(%Dictionary.MethodDefinition).%OpenId(cls_"||"_method)
	Return:'$ISOBJECT(def) $$$ERROR($$$GeneralError, $$$FormatText("%1: method %2 is not defined in the source of %3", className, method, cls))

	Set matcher = ##class(%Regex.Matcher).%New("\$\$\$RequireScope\(""([^""]+)""\)", def.Implementation.Read($$$MaxStringLength))
	Set:matcher.Locate() scope = matcher.Group(1)
	Return $$$OK
}

}
