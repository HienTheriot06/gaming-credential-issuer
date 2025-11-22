## Overview

This PR introduces the credential-issuer-registry smart contract, establishing an on-chain registry system for gaming credentials with cryptographic proof verification and oracle integration capabilities.

## Changes

### New Contract: credential-issuer-registry

A comprehensive credential registry system with the following features:

**Issuer Management**
- Issuer registration with metadata
- Issuer activation/deactivation controls
- Track total credentials issued per issuer
- Authorization validation for credential operations

**Credential Issuance**
- Record credentials with cryptographic proof hashes
- Support for expirable credentials
- Recipient and issuer tracking
- Metadata URI for additional credential data

**Proof Verification**
- Cryptographic proof hash registry
- Duplicate proof prevention
- Proof verification queries
- Integrity validation system

**Oracle Integration**
- Oracle registration and management
- Off-chain data verification support
- Oracle activation/deactivation controls
- Integration readiness for external data sources

**Revocation System**
- Credential revocation with audit trail
- Timestamp tracking for revocation events
- Revocation authority validation
- Immutable revocation history

**Query Interface**
- Retrieve credential information
- Get issuer details and statistics
- Check credential validity (not revoked, not expired)
- Query credentials by recipient and type
- List credentials issued by specific issuers

**Access Control**
- Administrator role management
- Issuer authorization checks
- Registry pause mechanism
- Multi-level permission system

## Technical Details

**Lines of Code:** 363
**Language:** Clarity
**Framework:** Clarinet

**Key Features:**
- No external dependencies or trait usage
- Clean, maintainable architecture
- Comprehensive error handling with 10 error codes
- Gas-efficient data structures with list limits
- Support for up to 100 credentials per recipient per type
- Support for up to 500 credentials per issuer

**Data Structures:**
- Credential issuers map with metadata
- Credentials map with proof hashes
- Recipient credentials tracking by type
- Issuer credentials list
- Proof registry for verification
- Oracle registry for off-chain integration

## Testing

Contract passes `clarinet check` with standard warnings for unchecked user inputs.

## Security

- Only active issuers can issue credentials
- Cryptographic proof hash prevents duplicates
- All administrative operations require authorization
- Immutable record of all credential operations
- Revocation requires issuer or admin authority
- Registry can be paused for emergency scenarios
