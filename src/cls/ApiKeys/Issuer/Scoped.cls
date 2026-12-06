/// Mixin for REST classes: declares the scopes that the API requires and checks them at compile time.
/// A subclass whose UrlMap has routes sets either SCOPE, one scope for every route, or XData UrlScopes, a scope for each route:
/// <Routes><Route Url="/orders" Method="GET" Scope="orders:read"/></Routes>
/// Every route needs a scope from the registry, otherwise the class does not compile.
Class ApiKeys.Issuer.Scoped [ DependsOn = ApiKeys.Issuer.ScopeRegistry ]
{

/// A scope for every route of the class; leave it empty when the class declares XData UrlScopes
Parameter SCOPE As STRING;

/// RequiredScope for a request that matches no route in XData UrlScopes; Authorize answers it with 404
Parameter NOROUTE = "(no route)";

ClassMethod RequiredScope(
	url As %String = "",
	method As %String = "") As %String [ CodeMode = objectgenerator ]
{
	If '##class(%Dictionary.CompiledXData).%ExistsId(%class.Name_"||UrlMap") {
		Do %code.WriteLine(" Return ..#SCOPE")
		Return $$$OK
	}
	Set sc = ##class(ApiKeys.Issuer.Scoped).Validate(%class.Name, $GET(%parameter("SCOPE")), .routes)
	Return:$$$ISERR(sc) sc
	If '##class(%Dictionary.CompiledXData).%ExistsId(%class.Name_"||UrlScopes") {
		Do %code.WriteLine(" Return ..#SCOPE")
		Return $$$OK
	}

	Do %code.WriteLine(" Set verb = $ZCONVERT(method, ""U"")")
	Do %code.WriteLine(" Set matcher = ##class(%Regex.Matcher).%New(""."")")
	For i=1:1:$GET(routes) {
		Set $LISTBUILD(type, path, verb, scope) = routes(i)
		If (type = "R")&&(path = "") {
			Do %code.WriteLine(" Return:(url = """")&&(verb = """_verb_""") """_scope_"""")
			Continue
		}
		Set pattern = ##class(ApiKeys.Issuer.Scoped).Pattern(path)_$SELECT(type="M": "(/.*)?", 1: "")
		Do %code.WriteLine(" Set matcher.Pattern = """_$REPLACE(pattern, """", """""")_"""")
		Do %code.WriteLine(" Return:matcher.Match(url)"_$SELECT(type="M": " """"", 1: "&&(verb = """_verb_""") """_scope_""""))
	}
	Do %code.WriteLine(" Return ..#NOROUTE")
	Return $$$OK
}

/// routes(n) = $LISTBUILD(type, url, method, scope) in UrlMap order: "R" for each method of a route, "M" for a Map
ClassMethod Validate(
	className As %String,
	scope As %String,
	Output routes) As %Status
{
	Kill routes
	Set sc = ..ReadRoutes(className, "UrlMap", .map, .extend)
	Return:$$$ISERR(sc) sc
	Return:extend $$$ERROR($$$GeneralError, $$$FormatText("%1: Extend=""true"" in UrlMap is not supported: inherited routes would not be checked", className))
	Return:'$DATA(map) $$$OK

	Set known = ##class(ApiKeys.Issuer.ScopeRegistry).All()
	Set byRoute = ##class(%Dictionary.CompiledXData).%ExistsId(className_"||UrlScopes")
	Return:(scope '= "")&&byRoute $$$ERROR($$$GeneralError, $$$FormatText("%1: set either parameter SCOPE or XData UrlScopes, not both", className))
	Return:(scope = "")&&'byRoute $$$ERROR($$$GeneralError, $$$FormatText("%1: parameter SCOPE or XData UrlScopes is required", className))
	Return:(scope '= "")&&'known.%IsDefined(scope) $$$ERROR($$$GeneralError, $$$FormatText("%1: scope '%2' is not declared in the scope registry", className, scope))

	If byRoute {
		Set sc = ..ReadRoutes(className, "UrlScopes", .declared)
		Return:$$$ISERR(sc) sc
		For i=1:1:$GET(declared) {
			Set $LISTBUILD(, url, method, routeScope) = declared(i)
			Set route = method_" "_url
			Return:$DATA(scopes(route)) $$$ERROR($$$GeneralError, $$$FormatText("%1: route %2 is declared twice in XData UrlScopes", className, route))
			Return:routeScope="" $$$ERROR($$$GeneralError, $$$FormatText("%1: route %2 has no Scope in XData UrlScopes", className, route))
			Return:'known.%IsDefined(routeScope) $$$ERROR($$$GeneralError, $$$FormatText("%1: route %2 requires scope '%3' that is not declared in the scope registry", className, route, routeScope))
			Set scopes(route) = routeScope
		}
	}

	For i=1:1:map {
		Set $LISTBUILD(type, url, method) = map(i)
		If type="M" {
			Set routes($INCREMENT(routes)) = map(i)
			Continue
		}
		Set route = method_" "_url
		Set routeScope = scope
		If byRoute {
			Return:'$DATA(scopes(route), routeScope) $$$ERROR($$$GeneralError, $$$FormatText("%1: route %2 has no scope in XData UrlScopes", className, route))
			Set used(route) = ""
		}
		Set routes($INCREMENT(routes)) = $LISTBUILD("R", url, method, routeScope)
	}

	Set route = ""
	For {
		Set route = $ORDER(scopes(route))
		Quit:route=""
		Return:'$DATA(used(route)) $$$ERROR($$$GeneralError, $$$FormatText("%1: XData UrlScopes declares route %2 that is not in UrlMap", className, route))
	}
	Return $$$OK
}

/// The regular expression that %CSP.REST builds for a route URL: ":name" matches one path segment
ClassMethod Pattern(url As %String) As %String [ Internal ]
{
	Set pattern = url
	For i=1:1:$LENGTH(url, "/") {
		Set:$EXTRACT($PIECE(url, "/", i))=":" $PIECE(pattern, "/", i) = "([^"_$CHAR(0)_"]+)"
	}
	Return $TRANSLATE(pattern, $CHAR(0), "/")
}

/// routes(n) = $LISTBUILD(type, url, method, scope): "R" for each method of a Route, "M" for a Map.
/// Disabled routes are left out, as %CSP.REST does. The compiled XData is read, so an inherited block is found too
ClassMethod ReadRoutes(
	className As %String,
	xdataName As %String,
	Output routes,
	Output extend As %Boolean) As %Status [ Private ]
{
	Kill routes
	Set extend = 0
	Set xdata = ##class(%Dictionary.CompiledXData).%OpenId(className_"||"_xdataName)
	Return:'$ISOBJECT(xdata) $$$OK
	Set:xdata.Origin'=className xdata = ##class(%Dictionary.CompiledXData).%OpenId(xdata.Origin_"||"_xdataName)
	Set sc = ##class(%XML.TextReader).ParseStream(xdata.Data, .reader)
	Return:$$$ISERR(sc) sc

	While reader.Read() {
		Continue:reader.NodeType'="element"
		Set name = reader.LocalName
		If name="Routes" {
			Set extend = ..Attribute(reader, "Extend")="true"
		} ElseIf name="Map" {
			Set routes($INCREMENT(routes)) = $LISTBUILD("M", ..Attribute(reader, "Prefix"))
		} ElseIf (name = "Route")&&(..Attribute(reader, "Disabled") '= "true") {
			Set url = ..Attribute(reader, "Url")
			Set scope = ..Attribute(reader, "Scope")
			Set methods = $ZSTRIP($ZCONVERT(..Attribute(reader, "Method"), "U"), "*W")
			For i=1:1:$LENGTH(methods, ",") {
				Set routes($INCREMENT(routes)) = $LISTBUILD("R", url, $PIECE(methods, ",", i), scope)
			}
		}
	}
	Return $$$OK
}

ClassMethod Attribute(
	reader As %XML.TextReader,
	name As %String) As %String [ CodeMode = expression, Private ]
{
$SELECT(reader.MoveToAttributeName(name): reader.Value, 1: "")
}

}
