ROUTINE ApiKeys [Type=INC]

#define ApiKeysToken ##class(ApiKeys.Issuer.Auth).Token()
#define RequireScope(%scope) if '##class(ApiKeys.Issuer.Auth).Allows(%scope) { do ##class(ApiKeys.Issuer.Auth).Forbidden(%scope) return $$$OK }
