# Health Record Vault Smart Contract

A secure, decentralized health records management system built on the Stacks blockchain using Clarity smart contracts. This contract enables patients to store encrypted health records, manage access permissions, and maintain a complete audit trail of all activities.

## 🏥 Overview

The Health Record Vault provides a patient-centric approach to managing medical records with granular access control, healthcare provider verification, and comprehensive audit logging. Patients maintain full ownership and control over their health data while enabling secure sharing with verified healthcare providers.

## ✨ Key Features

### 1. **Patient Record Management**
- Create and store health records with cryptographic hashes
- Support for encrypted and unencrypted records
- Record verification system for authenticity
- Metadata storage for additional context
- Track up to 100 records per patient

### 2. **Healthcare Provider System**
- Provider registration with specialization
- Admin-verified provider credentials
- Provider verification status tracking
- Only verified providers can request access

### 3. **Access Control**
- Time-based access permissions with expiry
- Granular permission levels (read-only, full-access, etc.)
- Access request and approval workflow
- Instant access revocation capability
- Automatic expiry enforcement

### 4. **Audit Trail**
- Complete activity logging
- Track all record creations, access grants, and revocations
- Immutable audit history on blockchain
- Actor and timestamp tracking

## 📋 Contract Functions

### Provider Management

#### `register-provider`
```clarity
(register-provider (name (string-utf8 100)) (specialization (string-utf8 50)))
```
Allows healthcare providers to register on the platform.
- **Parameters**: Provider name and medical specialization
- **Returns**: Success or error code
- **Note**: Providers start as unverified

#### `verify-provider`
```clarity
(verify-provider (provider principal))
```
Admin function to verify provider credentials.
- **Access**: Contract owner only
- **Effect**: Enables provider to request patient access

### Record Management

#### `create-record`
```clarity
(create-record 
  (record-hash (string-ascii 64))
  (record-type (string-ascii 50))
  (encrypted bool)
  (metadata (string-utf8 256)))
```
Creates a new health record.
- **record-hash**: SHA-256 hash of the actual record (64 chars)
- **record-type**: Type of record (e.g., "lab-result", "prescription")
- **encrypted**: Whether the record is encrypted
- **metadata**: Additional information about the record

#### `verify-record`
```clarity
(verify-record (record-id uint))
```
Admin function to mark a record as verified.
- **Access**: Contract owner only
- **Use case**: Verify authenticity of uploaded records

### Access Control

#### `grant-access`
```clarity
(grant-access 
  (provider principal)
  (expiry uint)
  (permission-level (string-ascii 20)))
```
Patient grants access to a verified provider.
- **expiry**: Block height when access expires
- **permission-level**: "read-only", "full-access", etc.
- **Requirement**: Provider must be verified

#### `revoke-access`
```clarity
(revoke-access (provider principal))
```
Instantly revokes provider access to patient records.

#### `request-access`
```clarity
(request-access (patient principal) (reason (string-utf8 256)))
```
Provider requests access to patient records.
- **reason**: Medical justification for access
- **Creates**: Pending access request for patient review

#### `respond-to-request`
```clarity
(respond-to-request 
  (request-id uint)
  (approved bool)
  (expiry uint)
  (permission-level (string-ascii 20)))
```
Patient approves or rejects an access request.
- **approved**: true to grant access, false to deny
- **If approved**: Automatically creates access permission

### Read-Only Functions

- `get-record`: Retrieve record details by ID
- `get-patient-records`: Get all record IDs for a patient
- `check-access`: Verify if provider has current access to patient
- `get-provider-info`: Retrieve provider registration details
- `get-access-request`: View access request details
- `get-audit-entry`: Retrieve audit log entry
- `get-total-records`: Total number of records in system
- `get-total-requests`: Total number of access requests
- `get-permission-details`: View specific access permission

## 🔒 Security Features

### Input Validation
- All string inputs validated for length constraints
- Record hashes must be exactly 64 characters (SHA-256)
- Expiry times must be in the future
- Numeric IDs validated against counters

### Access Control
- Provider verification required for access requests
- Owner-only administrative functions
- Automatic expiry enforcement on permissions
- Patient-only control over their records

### Data Integrity
- Immutable audit trail
- Cryptographic hash storage
- Blockchain-based record keeping
- No modification of historical data

## 📊 Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | `err-owner-only` | Function requires contract owner |
| u101 | `err-not-found` | Resource not found |
| u102 | `err-unauthorized` | Caller lacks required permissions |
| u103 | `err-already-exists` | Resource already exists |
| u104 | `err-invalid-input` | Input validation failed |
| u105 | `err-expired` | Access permission expired |
| u106 | `err-not-verified` | Provider not verified |

## 🚀 Usage Examples

### Patient: Creating a Record
```clarity
(contract-call? .health-vault create-record
  "a7b8c9d0e1f2a3b4c5d6e7f8a9b0c1d2e3f4a5b6c7d8e9f0a1b2c3d4e5f6a7b8"
  "blood-test"
  true
  u"Complete blood count performed on 2024-11-01")
```

### Patient: Granting Access
```clarity
(contract-call? .health-vault grant-access
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
  u500000  ;; Expiry at block 500000
  "read-only")
```

### Provider: Requesting Access
```clarity
(contract-call? .health-vault request-access
  'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE
  u"Patient requires consultation for test results review")
```

### Patient: Responding to Request
```clarity
(contract-call? .health-vault respond-to-request
  u1        ;; Request ID
  true      ;; Approved
  u520000   ;; Expiry block
  "full-access")
```

## 🛠️ Deployment

1. Deploy the contract to Stacks blockchain
2. Contract deployer becomes the contract owner
3. Configure admin access for provider verification
4. Providers register and await verification
5. Patients can immediately start creating records

## 📈 Limitations

- Maximum 100 records per patient (adjustable)
- Record hash must be exactly 64 characters
- String length limits enforced for efficiency
- Access permissions require manual renewal after expiry

## 🔐 Best Practices

1. **For Patients**:
   - Always use SHA-256 hashes for record integrity
   - Encrypt sensitive records off-chain before uploading
   - Set reasonable expiry times on access permissions
   - Regularly review and revoke unnecessary access
   - Monitor audit trail for suspicious activity

2. **For Providers**:
   - Complete verification before requesting access
   - Provide clear, professional reasons for access requests
   - Respect access expiry and re-request when needed
   - Never share accessed information without patient consent

3. **For Administrators**:
   - Verify provider credentials thoroughly
   - Monitor audit logs for unusual patterns
   - Maintain backup of verification documentation

