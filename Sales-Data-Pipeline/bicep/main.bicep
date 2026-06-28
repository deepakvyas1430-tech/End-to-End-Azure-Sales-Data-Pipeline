// main.bicep
// Infrastructure deployment for Sales Data Pipeline
// Author: Senior Azure Data Engineer

@description('The primary location for resources.')
param location string = resourceGroup().location

@description('Prefix for resource names to ensure uniqueness.')
@maxLength(10)
param resourcePrefix string = 'salesdp'

@description('The administrator login username for the Azure SQL server.')
param sqlAdminUsername string = 'sqladmin'

@description('The administrator login password for the Azure SQL server.')
@secure()
param sqlAdminPassword string

@description('The tenant ID for Azure Key Vault.')
param tenantId string = subscription().tenantId

// Variables for resource naming
var storageAccountName = toLower('${resourcePrefix}adls${uniqueString(resourceGroup().id)}')
var sqlServerName = toLower('${resourcePrefix}sqlserver-${uniqueString(resourceGroup().id)}')
var sqlDatabaseName = 'SalesDataWarehouse'
var dataFactoryName = toLower('${resourcePrefix}adf-${uniqueString(resourceGroup().id)}')
var keyVaultName = toLower('${resourcePrefix}kv-${uniqueString(resourceGroup().id)}')

// 1. Azure Data Lake Storage Gen2 (Hierarchical Namespace Enabled)
resource storageAccount 'Microsoft.Storage/storageAccounts@2022-09-01' = {
  name: storageAccountName
  location: location
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    isHnsEnabled: true // Enable ADLS Gen2 hierarchical namespace
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
  }
}

// Storage Blob Container
resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2022-09-01' = {
  parent: storageAccount
  name: 'default'
}

resource salesContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2022-09-01' = {
  parent: blobService
  name: 'sales-data'
  properties: {
    publicAccess: 'None'
  }
}

// 2. Azure Data Factory
resource dataFactory 'Microsoft.DataFactory/factories@2018-06-01' = {
  name: dataFactoryName
  location: location
  identity: {
    type: 'SystemAssigned' // Enabling Managed Identity for secure authentication
  }
  properties: {}
}

// 3. Azure SQL logical server & database
resource sqlServer 'Microsoft.Sql/servers@2021-11-01' = {
  name: sqlServerName
  location: location
  properties: {
    administratorLogin: sqlAdminUsername
    administratorLoginPassword: sqlAdminPassword
    version: '12.0'
  }
}

// SQL Database (Basic Tier for cost-efficiency in dev/test)
resource sqlDatabase 'Microsoft.Sql/servers/databases@2021-11-01' = {
  parent: sqlServer
  name: sqlDatabaseName
  location: location
  sku: {
    name: 'Basic'
    tier: 'Basic'
    capacity: 5
  }
  properties: {
    collation: 'SQL_Latin1_General_CP1_CI_AS'
    maxSizeBytes: 2147483648 // 2GB
  }
}

// Firewall Rule to allow Azure services & resources to access the SQL Server
resource sqlFirewallAllowAzure 'Microsoft.Sql/servers/firewallRules@2021-11-01' = {
  parent: sqlServer
  name: 'AllowAllWindowsAzureIps'
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
}

// 4. Azure Key Vault
resource keyVault 'Microsoft.KeyVault/vaults@2022-07-01' = {
  name: keyVaultName
  location: location
  properties: {
    enabledForDeployment: true
    enabledForTemplateDeployment: true
    enabledForDiskEncryption: true
    tenantId: tenantId
    sku: {
      name: 'standard'
      family: 'A'
    }
    // Grant ADF Managed Identity permissions to read secrets
    accessPolicies: [
      {
        objectId: dataFactory.identity.principalId
        tenantId: tenantId
        permissions: {
          secrets: [
            'get'
            'list'
          ]
        }
      }
    ]
  }
}

// Secret for SQL Connection String in Key Vault
resource sqlConnStringSecret 'Microsoft.KeyVault/vaults/secrets@2022-07-01' = {
  parent: keyVault
  name: 'SqlConnectionString'
  properties: {
    value: 'Server=tcp:${sqlServer.properties.fullyQualifiedDomainName},1433;Initial Catalog=${sqlDatabaseName};User ID=${sqlAdminUsername};Password=${sqlAdminPassword};Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;'
  }
}

// Outputs for deployment validation
output storageAccountName string = storageAccountName
output dataFactoryName string = dataFactoryName
output sqlServerFullyQualifiedDomainName string = sqlServer.properties.fullyQualifiedDomainName
output keyVaultName string = keyVaultName
