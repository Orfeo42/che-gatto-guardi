package db

//go:generate go tool moq -rm -out dbmock/dbtx_mock.go -pkg dbmock . DBTX:MockDBTX
