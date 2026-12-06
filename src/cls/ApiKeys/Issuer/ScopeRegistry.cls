/// The application extends this class and declares its scopes in XData Scopes
Class ApiKeys.Issuer.ScopeRegistry Extends %RegisteredObject
{

/// {"scope": "description"}
XData Scopes [ MimeType = application/json ]
{
{}
}

/// A scope name is a scope-token of OAuth 2.0 (RFC 6749, 3.3)
Parameter NAMEPATTERN = "[!#-\[\]-~]+";

ClassMethod All() As %DynamicObject
{
	Set res = {}
	Set sql = "SELECT parent FROM %Dictionary.XDataDefinition WHERE Name = 'Scopes' AND parent->Super [ ?"
	Set rs = ##class(%SQL.Statement).%ExecDirect(, sql, ##class(ApiKeys.Issuer.ScopeRegistry).%ClassName(1))
	While rs.%Next() {
		Set xdata = ##class(%Dictionary.XDataDefinition).%OpenId(rs.parent_"||Scopes")
		Set iter = {}.%FromJSON(xdata.Data).%GetIterator()
		While iter.%GetNext(.scope, .descr) {
			Do:..IsValidName(scope) res.%Set(scope, descr)
		}
	}
	Return res
}

ClassMethod IsValidName(scope As %String) As %Boolean [ CodeMode = expression ]
{
$MATCH(scope, ..#NAMEPATTERN)
}

/// A subclass with an invalid scope name or invalid JSON in XData Scopes does not compile
ClassMethod CheckScopes() [ CodeMode = objectgenerator, Internal ]
{
	Do %code.WriteLine(" Quit")
	Set xdata = ##class(%Dictionary.XDataDefinition).%OpenId(%class.Name_"||Scopes")
	Return:'$ISOBJECT(xdata) $$$OK
	Try {
		Set scopes = {}.%FromJSON(xdata.Data)
	} Catch {
		Return $$$ERROR($$$GeneralError, $$$FormatText("%1: XData Scopes is not valid JSON", %class.Name))
	}

	Set iter = scopes.%GetIterator()
	While iter.%GetNext(.scope) {
		Return:'$MATCH(scope, %parameter("NAMEPATTERN")) $$$ERROR($$$GeneralError, $$$FormatText("%1: scope name '%2' is not allowed: use printable ASCII characters except space, double quote and backslash", %class.Name, scope))
	}
	Return $$$OK
}

}
