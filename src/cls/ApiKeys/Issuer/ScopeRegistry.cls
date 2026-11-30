/// The application extends this class and declares its scopes in XData Scopes
Class ApiKeys.Issuer.ScopeRegistry Extends %RegisteredObject
{

/// {"scope": "description"}
XData Scopes [ MimeType = application/json ]
{
{}
}

ClassMethod All() As %DynamicObject
{
	Set res = {}
	Set sql = "SELECT parent FROM %Dictionary.XDataDefinition WHERE Name = 'Scopes' AND parent->Super [ ?"
	Set rs = ##class(%SQL.Statement).%ExecDirect(, sql, ##class(ApiKeys.Issuer.ScopeRegistry).%ClassName(1))
	While rs.%Next() {
		Set xdata = ##class(%Dictionary.XDataDefinition).%OpenId(rs.parent_"||Scopes")
		Set iter = {}.%FromJSON(xdata.Data).%GetIterator()
		While iter.%GetNext(.scope, .descr) {
			Do res.%Set(scope, descr)
		}
	}
	Return res
}

}
