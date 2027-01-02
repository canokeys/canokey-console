use canokey::{piv, Error, ErrorKind, SecretBytes};
use std::str::FromStr;

use const_oid::ObjectIdentifier;
use der::asn1::{Any, BitString, Ia5String, Uint};
use der::{Decode, Encode, EncodePem, Sequence, Tagged};
use ed25519_dalek::pkcs8::DecodePrivateKey as Ed25519DecodePrivateKey;
use ed25519_dalek::SigningKey as Ed25519SigningKey;
use p256::elliptic_curve::sec1::ToSec1Point;
use rsa::pkcs1::DecodeRsaPrivateKey;
use rsa::pkcs8::{DecodePublicKey, EncodePublicKey};
use rsa::traits::{PrivateKeyParts, PublicKeyParts};
use rsa::PrivateKey as RsaPrivateKey;
use sha2::{Digest, Sha256, Sha384, Sha512};
use x509_cert::attr::Attributes;
use x509_cert::certificate::Version as CertificateVersion;
use x509_cert::ext::pkix::name::GeneralName;
use x509_cert::ext::pkix::{BasicConstraints, ExtendedKeyUsage, KeyUsage, SubjectAltName};
use x509_cert::ext::{Extension, ToExtension};
use x509_cert::name::Name;
use x509_cert::request::{CertReq, CertReqInfo, ExtensionReq, Version as RequestVersion};
use x509_cert::serial_number::SerialNumber;
use x509_cert::time::{Time, Validity};
use x509_cert::{AlgorithmIdentifier, SubjectPublicKeyInfo};

use super::crypto::X509CertData;
use super::crypto::{parse_x509_cert_from_der, parse_x509_cert_from_pem, sm2_message_digest};

const PIV_RSA1024: u8 = 0x06;
const PIV_RSA2048: u8 = 0x07;
const PIV_RSA3072: u8 = 0x05;
const PIV_RSA4096: u8 = 0x16;
const PIV_ECC_P256: u8 = 0x11;
const PIV_ECC_P384: u8 = 0x14;
const PIV_ECC_P521: u8 = 0x15;
const PIV_SECP256K1: u8 = 0x53;
const PIV_SM2: u8 = 0x54;
const PIV_ED25519: u8 = 0xE0;
const PIV_X25519: u8 = 0xE1;
const PIV_MLDSA65: u8 = 0xE2;
const PIV_MLKEM768: u8 = 0xE3;
const PIV_MLDSA44: u8 = 0xE4;
const PIV_MLKEM512: u8 = 0xE5;
const PIV_MLDSA87: u8 = 0xE6;
const PIV_MLKEM1024: u8 = 0xE7;
const PIV_ED448: u8 = 0xE8;
const PIV_X448: u8 = 0xE9;

const OID_RSA_ENCRYPTION: ObjectIdentifier = ObjectIdentifier::new_unwrap("1.2.840.113549.1.1.1");
const OID_EC_PUBLIC_KEY: ObjectIdentifier = ObjectIdentifier::new_unwrap("1.2.840.10045.2.1");
const OID_P256: ObjectIdentifier = ObjectIdentifier::new_unwrap("1.2.840.10045.3.1.7");
const OID_P384: ObjectIdentifier = ObjectIdentifier::new_unwrap("1.3.132.0.34");
const OID_P521: ObjectIdentifier = ObjectIdentifier::new_unwrap("1.3.132.0.35");
const OID_SECP256K1: ObjectIdentifier = ObjectIdentifier::new_unwrap("1.3.132.0.10");
const OID_SM2: ObjectIdentifier = ObjectIdentifier::new_unwrap("1.2.156.10197.1.301");
const OID_ED448: ObjectIdentifier = ObjectIdentifier::new_unwrap("1.3.101.113");
const OID_X448: ObjectIdentifier = ObjectIdentifier::new_unwrap("1.3.101.111");
const OID_MLDSA87: ObjectIdentifier = ObjectIdentifier::new_unwrap("2.16.840.1.101.3.4.3.19");
const OID_MLKEM1024: ObjectIdentifier = ObjectIdentifier::new_unwrap("2.16.840.1.101.3.4.4.3");
const OID_ED25519: ObjectIdentifier = ObjectIdentifier::new_unwrap("1.3.101.112");
const OID_X25519: ObjectIdentifier = ObjectIdentifier::new_unwrap("1.3.101.110");
const OID_MLDSA65: ObjectIdentifier = ObjectIdentifier::new_unwrap("2.16.840.1.101.3.4.3.18");
const OID_MLKEM768: ObjectIdentifier = ObjectIdentifier::new_unwrap("2.16.840.1.101.3.4.4.2");
const OID_MLDSA44: ObjectIdentifier = ObjectIdentifier::new_unwrap("2.16.840.1.101.3.4.3.17");
const OID_MLKEM512: ObjectIdentifier = ObjectIdentifier::new_unwrap("2.16.840.1.101.3.4.4.1");

#[derive(Clone)]
pub struct PivPublicKeyData {
    pub subject_public_key_info: Vec<u8>,
    pub raw_public_key: Vec<u8>,
}

/// Import key components remain in zeroizing Rust owners. Only public metadata crosses FRB.
#[flutter_rust_bridge::frb(opaque)]
pub struct PivPrivateKeyData {
    algorithm: u8,
    components: Vec<SecretBytes>,
    subject_public_key_info: Vec<u8>,
}

impl PivPrivateKeyData {
    #[flutter_rust_bridge::frb(sync, getter)]
    pub fn algorithm(&self) -> u8 {
        self.algorithm
    }

    #[flutter_rust_bridge::frb(sync, getter)]
    pub fn subject_public_key_info(&self) -> Vec<u8> {
        self.subject_public_key_info.clone()
    }

    /// Wipe the import components. Idempotent; previously constructed operations own their copy.
    #[flutter_rust_bridge::frb(sync)]
    pub fn close(&mut self) {
        self.components.clear();
    }

    pub(crate) fn material(
        &self,
        algorithm: piv::Algorithm,
    ) -> Result<piv::PrivateKeyMaterial, Error> {
        match self.components.as_slice() {
            [p, q, dp, dq, qinv] => piv::PrivateKeyMaterial::rsa_crt(
                algorithm,
                [
                    p.as_bytes(),
                    q.as_bytes(),
                    dp.as_bytes(),
                    dq.as_bytes(),
                    qinv.as_bytes(),
                ],
            ),
            [scalar] if algorithm == piv::Algorithm::Ed25519 => {
                piv::PrivateKeyMaterial::ed25519_seed(scalar.as_bytes())
            }
            [scalar] if algorithm == piv::Algorithm::Ed448 => {
                piv::PrivateKeyMaterial::ed448_seed(scalar.as_bytes())
            }
            [scalar] if algorithm == piv::Algorithm::X448 => {
                piv::PrivateKeyMaterial::x448_key(scalar.as_bytes())
            }
            [scalar] => piv::PrivateKeyMaterial::ec_scalar(algorithm, scalar.as_bytes()),
            _ => Err(Error::new(ErrorKind::OperationStateError)),
        }
    }
}

pub struct PivImportFileData {
    pub private_key: Option<PivPrivateKeyData>,
    pub certificate: Option<X509CertData>,
}

pub struct SelfSignedCertificateParams {
    pub common_name: String,
    pub organization: Option<String>,
    pub organizational_unit: Option<String>,
    pub country: Option<String>,
    pub subject_public_key_info: Vec<u8>,
    pub serial_number: Vec<u8>,
    pub not_before: String,
    pub not_after: String,
    pub subject_alternative_names: Vec<String>,
    /// RFC 5280 bits 0–4; zero omits Key Usage. CA usages are not supported.
    pub key_usage: u16,
    pub key_usage_critical: bool,
    pub extended_key_usage: Vec<String>,
    pub include_basic_constraints: bool,
}

#[derive(Sequence)]
struct EcSignature {
    r: Uint,
    s: Uint,
}

#[derive(Sequence)]
struct TbsCertificate {
    #[asn1(context_specific = "0", tag_mode = "EXPLICIT")]
    version: CertificateVersion,
    serial_number: SerialNumber,
    signature: AlgorithmIdentifier,
    issuer: Name,
    validity: Validity,
    subject: Name,
    subject_public_key_info: SubjectPublicKeyInfo,
    #[asn1(context_specific = "3", tag_mode = "EXPLICIT", optional = "true")]
    extensions: Option<Vec<Extension>>,
}

#[derive(Sequence)]
struct SignedDerObject {
    body: Any,
    algorithm: AlgorithmIdentifier,
    signature: BitString,
}

pub fn build_piv_public_key(algorithm: u8, card_data: Vec<u8>) -> Result<PivPublicKeyData, String> {
    let key_data = card_data.as_slice();

    let tags: &[u32] = match algorithm {
        PIV_RSA1024 | PIV_RSA2048 | PIV_RSA3072 | PIV_RSA4096 => {
            let modulus = tlv_value(key_data, &[0x81])?;
            let exponent = tlv_value(key_data, &[0x82])?;
            let public_key = rsa::PublicKey::new(
                rsa::BoxedUint::from_be_slice_vartime(modulus),
                rsa::BoxedUint::from_be_slice_vartime(exponent),
            )
            .map_err(|error| {
                format!(
                    "invalid RSA public key: {error} (modulus: {} bytes, exponent: {} bytes)",
                    modulus.len(),
                    exponent.len()
                )
            })?;
            let spki = public_key
                .to_public_key_der()
                .map_err(|_| "failed to encode RSA public key")?
                .as_bytes()
                .to_vec();
            return Ok(PivPublicKeyData {
                subject_public_key_info: spki,
                raw_public_key: Vec::new(),
            });
        }
        PIV_ECC_P256 | PIV_ECC_P384 | PIV_ECC_P521 | PIV_SECP256K1 | PIV_SM2 | PIV_ED25519
        | PIV_X25519 | PIV_ED448 | PIV_X448 => &[0x86],
        // Firmware 4.0 separates signature and KEM public keys. The two
        // algorithms also available in 3.1 used the shared 0x86 tag there.
        PIV_MLDSA44 | PIV_MLDSA87 => &[0x87],
        PIV_MLKEM512 | PIV_MLKEM1024 => &[0x88],
        PIV_MLDSA65 => &[0x87, 0x86],
        PIV_MLKEM768 => &[0x88, 0x86],
        _ => return Err("unsupported PIV public key algorithm".into()),
    };
    public_key_data(algorithm, tlv_value(key_data, tags)?.to_vec())
}

pub fn parse_piv_public_key_info(
    algorithm: u8,
    subject_public_key_info: Vec<u8>,
) -> Result<PivPublicKeyData, String> {
    let spki = SubjectPublicKeyInfo::from_der(&subject_public_key_info)
        .map_err(|_| "invalid subject public key info")?;
    if algorithm_from_spki(&spki)? != algorithm {
        return Err("subject public key algorithm does not match slot algorithm".into());
    }
    let raw = spki
        .subject_public_key
        .as_bytes()
        .ok_or("subject public key is not byte-aligned")?
        .to_vec();
    if !is_rsa(algorithm) {
        validate_raw_public_key(algorithm, &raw)?;
    }
    Ok(PivPublicKeyData {
        subject_public_key_info,
        raw_public_key: if is_rsa(algorithm) { Vec::new() } else { raw },
    })
}

pub fn parse_piv_import_file(bytes: Vec<u8>) -> Result<PivImportFileData, String> {
    if let Ok(text) = std::str::from_utf8(&bytes) {
        if text.contains("-----BEGIN ") {
            return parse_piv_pem_file(text);
        }
    }

    let certificate = parse_x509_cert_from_der(bytes.clone()).ok();
    if certificate.is_some() {
        return Ok(PivImportFileData {
            private_key: None,
            certificate,
        });
    }
    let private_key = parse_private_key_der(&bytes)
        .ok_or_else(|| "unsupported or invalid private key file".to_string())?;
    Ok(PivImportFileData {
        private_key: Some(private_key),
        certificate: None,
    })
}

pub fn prepare_piv_csr(
    common_name: String,
    organization: Option<String>,
    organizational_unit: Option<String>,
    country: Option<String>,
    subject_public_key_info: Vec<u8>,
    subject_alternative_names: Vec<String>,
) -> Result<Vec<u8>, String> {
    let subject = subject_name(common_name, organization, organizational_unit, country)?;
    let public_key = SubjectPublicKeyInfo::from_der(&subject_public_key_info)
        .map_err(|_| "invalid subject public key info")?;
    let mut attributes = Attributes::new();
    if !subject_alternative_names.is_empty() {
        let extension = subject_alt_name_extension(&subject, subject_alternative_names)?;
        attributes
            .insert(
                ExtensionReq(vec![extension])
                    .try_into()
                    .map_err(der_error)?,
            )
            .map_err(der_error)?;
    }
    CertReqInfo {
        version: RequestVersion::V1,
        subject,
        public_key,
        attributes,
    }
    .to_der()
    .map_err(der_error)
}

pub fn finish_piv_csr(
    certification_request_info: Vec<u8>,
    algorithm: u8,
    signature: Vec<u8>,
) -> Result<String, String> {
    let info = CertReqInfo::from_der(&certification_request_info)
        .map_err(|_| "invalid certification request info")?;
    if algorithm_from_spki(&info.public_key)? != algorithm {
        return Err("CSR signature algorithm does not match public key".into());
    }
    let request = CertReq {
        info,
        algorithm: signature_algorithm(algorithm)?,
        signature: BitString::from_bytes(&normalize_signature(algorithm, &signature)?)
            .map_err(der_error)?,
    };
    request.to_pem(der::pem::LineEnding::LF).map_err(der_error)
}

/// Check the certificate's role and validity, not macOS trust or account policy.
pub fn piv_certificate_supports_macos(
    der: Vec<u8>,
    expected_public_key: Vec<u8>,
    slot: u8,
    now_unix: i64,
) -> bool {
    use x509_info::ExtensionDetails;
    let Ok(cert) = x509_info::parse_der(&der, Default::default()) else {
        return false;
    };
    if cert.public_key.spki_der != expected_public_key || !cert.validity.contains(now_unix) {
        return false;
    }
    let mut usage = None;
    let mut eku = None;
    for ext in &cert.extensions {
        if !matches!(ext.oid.as_str(), "2.5.29.19" | "2.5.29.15" | "2.5.29.37") {
            continue;
        }
        if ext.duplicate {
            return false;
        }
        match &ext.details {
            ExtensionDetails::BasicConstraints { ca: false, .. } => {}
            ExtensionDetails::KeyUsage(value) => usage = Some(value),
            ExtensionDetails::ExtendedKeyUsage(value) => eku = Some(value),
            _ => return false,
        }
    }
    let allows_eku = |client_auth| {
        eku.is_none_or(|purposes| {
            purposes
                .iter()
                .any(|p| p.oid == "2.5.29.37.0" || (client_auth && p.oid == "1.3.6.1.5.5.7.3.2"))
        })
    };
    let Ok(spki) = SubjectPublicKeyInfo::from_der(&expected_public_key) else {
        return false;
    };
    let Ok(algorithm) = algorithm_from_spki(&spki) else {
        return false;
    };
    if algorithm != PIV_ECC_P256 && algorithm != PIV_RSA2048 {
        return false;
    }
    match slot {
        0x9A => usage.is_none_or(|ext| ext.digital_signature) && allows_eku(true),
        0x9D => {
            usage.is_none_or(|ext| {
                if algorithm == PIV_RSA2048 {
                    ext.key_encipherment
                } else {
                    ext.key_agreement
                }
            }) && allows_eku(false)
        }
        _ => false,
    }
}

pub fn prepare_self_signed_certificate(
    params: SelfSignedCertificateParams,
) -> Result<Vec<u8>, String> {
    let subject = subject_name(
        params.common_name,
        params.organization,
        params.organizational_unit,
        params.country,
    )?;
    let public_key = SubjectPublicKeyInfo::from_der(&params.subject_public_key_info)
        .map_err(|_| "invalid subject public key info")?;
    let algorithm = algorithm_from_spki(&public_key)?;
    let signature = signature_algorithm(algorithm)?;
    if params.key_usage & !0x1f != 0 {
        return Err("unsupported end-entity key usage".into());
    }
    let mut extensions = Vec::new();
    if params.include_basic_constraints {
        extensions.push(
            BasicConstraints {
                ca: false,
                path_len_constraint: None,
            }
            .to_extension(&subject, &[])
            .map_err(der_error)?,
        );
    }
    if params.key_usage != 0 {
        let mut extension = KeyUsage(
            der::flagset::FlagSet::new(params.key_usage).map_err(|_| "invalid key usage")?,
        )
        .to_extension(&subject, &[])
        .map_err(der_error)?;
        extension.critical = params.key_usage_critical;
        extensions.push(extension);
    }
    if !params.extended_key_usage.is_empty() {
        let oids = params
            .extended_key_usage
            .iter()
            .map(|oid| {
                ObjectIdentifier::from_str(oid).map_err(|_| "invalid extended key usage OID")
            })
            .collect::<Result<Vec<_>, _>>()?;
        let mut extension = ExtendedKeyUsage(oids)
            .to_extension(&subject, &[])
            .map_err(der_error)?;
        extension.critical = false;
        extensions.push(extension);
    }
    if !params.subject_alternative_names.is_empty() {
        extensions.push(subject_alt_name_extension(
            &subject,
            params.subject_alternative_names,
        )?);
    }
    let extensions = if extensions.is_empty() {
        None
    } else {
        Some(extensions)
    };
    TbsCertificate {
        version: CertificateVersion::V3,
        serial_number: SerialNumber::new(&params.serial_number).map_err(der_error)?,
        signature,
        issuer: subject.clone(),
        validity: Validity::new(
            Time::from_str(&params.not_before).map_err(|_| "invalid not-before time")?,
            Time::from_str(&params.not_after).map_err(|_| "invalid not-after time")?,
        ),
        subject,
        subject_public_key_info: public_key,
        extensions,
    }
    .to_der()
    .map_err(der_error)
}

pub fn finish_self_signed_certificate(
    tbs_certificate: Vec<u8>,
    algorithm: u8,
    signature: Vec<u8>,
) -> Result<Vec<u8>, String> {
    let parsed =
        TbsCertificate::from_der(&tbs_certificate).map_err(|_| "invalid TBS certificate")?;
    let algorithm_identifier = signature_algorithm(algorithm)?;
    if parsed.signature != algorithm_identifier {
        return Err("certificate signature algorithm does not match TBS certificate".into());
    }
    let body = Any::from_der(&tbs_certificate).map_err(|_| "invalid TBS certificate")?;
    if body.tag() != der::Tag::Sequence {
        return Err("invalid TBS certificate".into());
    }
    SignedDerObject {
        body,
        algorithm: algorithm_identifier,
        signature: BitString::from_bytes(&normalize_signature(algorithm, &signature)?)
            .map_err(der_error)?,
    }
    .to_der()
    .map_err(der_error)
}

pub fn prepare_piv_signing_input(
    algorithm: u8,
    data: Vec<u8>,
    public_key: Option<Vec<u8>>,
) -> Result<Vec<u8>, String> {
    match algorithm {
        PIV_RSA1024 | PIV_RSA2048 | PIV_RSA3072 | PIV_RSA4096 => {
            rsa_pkcs1_v15_input(algorithm, &data)
        }
        PIV_ECC_P256 | PIV_SECP256K1 => Ok(Sha256::digest(data).to_vec()),
        PIV_ECC_P384 => Ok(Sha384::digest(data).to_vec()),
        PIV_ECC_P521 => Ok(Sha512::digest(data).to_vec()),
        PIV_SM2 => sm2_message_digest(
            data,
            public_key.ok_or_else(|| "SM2 public key is required".to_string())?,
        ),
        PIV_ED25519 | PIV_ED448 | PIV_MLDSA65 | PIV_MLDSA44 | PIV_MLDSA87 => Ok(data),
        _ => Err("unsupported PIV signing algorithm".into()),
    }
}

fn parse_piv_pem_file(text: &str) -> Result<PivImportFileData, String> {
    let mut private_key = None;
    let mut certificate = None;
    let mut has_private_key_block = false;
    for block in pem_blocks(text) {
        if certificate.is_none() && block.starts_with("-----BEGIN CERTIFICATE-----") {
            certificate = parse_x509_cert_from_pem(block.to_string()).ok();
        }
        if block.contains("PRIVATE KEY-----") {
            has_private_key_block = true;
            if private_key.is_none() {
                private_key = parse_private_key_pem(block);
            }
        }
    }
    if has_private_key_block && private_key.is_none() {
        return Err("PEM contains an unsupported or invalid private key".into());
    }
    if private_key.is_none() && certificate.is_none() {
        return Err("unsupported or invalid PEM file".into());
    }
    Ok(PivImportFileData {
        private_key,
        certificate,
    })
}

fn pem_blocks(text: &str) -> Vec<&str> {
    let mut blocks = Vec::new();
    let mut rest = text;
    while let Some(begin_offset) = rest.find("-----BEGIN ") {
        rest = &rest[begin_offset..];
        let label_start = "-----BEGIN ".len();
        let label_and_rest = &rest[label_start..];
        let Some(label_end) = label_and_rest.find("-----") else {
            break;
        };
        let label = &label_and_rest[..label_end];
        let end_marker = format!("-----END {label}-----");
        let Some(end_offset) = rest.find(&end_marker) else {
            break;
        };
        let end = end_offset + end_marker.len();
        blocks.push(&rest[..end]);
        rest = &rest[end..];
    }
    blocks
}

fn parse_private_key_pem(pem: &str) -> Option<PivPrivateKeyData> {
    if let Ok(key) = RsaPrivateKey::from_pkcs8_pem(pem) {
        return rsa_private_key_data(key).ok();
    }
    if let Ok(key) = RsaPrivateKey::from_pkcs1_pem(pem) {
        return rsa_private_key_data(key).ok();
    }
    if let Ok(("PRIVATE KEY", doc)) = der::SecretDocument::from_pem(pem) {
        if let Some(key) = parse_448_private_key(doc.as_bytes()) {
            return Some(key);
        }
    }
    parse_ec_private_key_pem(pem).or_else(|| {
        Ed25519SigningKey::from_pkcs8_pem(pem)
            .ok()
            .and_then(|key| ed25519_private_key_data(key).ok())
    })
}

fn parse_private_key_der(der: &[u8]) -> Option<PivPrivateKeyData> {
    RsaPrivateKey::from_pkcs8_der(der)
        .or_else(|_| RsaPrivateKey::from_pkcs1_der(der))
        .ok()
        .and_then(|key| rsa_private_key_data(key).ok())
        .or_else(|| parse_ec_private_key_der(der))
        .or_else(|| parse_448_private_key(der))
        .or_else(|| {
            Ed25519SigningKey::from_pkcs8_der(der)
                .ok()
                .and_then(|key| ed25519_private_key_data(key).ok())
        })
}

// RFC 8410 wraps the seed/scalar in an inner OCTET STRING. Derive the
// public key here so certificate matching never needs private bytes in Dart.
fn parse_448_private_key(der: &[u8]) -> Option<PivPrivateKeyData> {
    use ed448_goldilocks_plus::{x448, SigningKey};
    let info = pkcs8::PrivateKeyInfoRef::from_der(der).ok()?;
    if info.algorithm.parameters.is_some() {
        return None;
    }
    let raw = <&der::asn1::OctetStringRef>::from_der(info.private_key.as_bytes())
        .ok()?
        .as_bytes();
    let (algorithm, public) = match info.algorithm.oid {
        OID_ED448 => (
            PIV_ED448,
            SigningKey::try_from(raw)
                .ok()?
                .verifying_key()
                .to_bytes()
                .to_vec(),
        ),
        OID_X448 => {
            let secret = x448::StaticSecret::from(<[u8; 56]>::try_from(raw).ok()?);
            (PIV_X448, x448::PublicKey::from(&secret).to_bytes().to_vec())
        }
        _ => return None,
    };
    if let Some(expected) = info.public_key {
        if expected.as_bytes()? != public {
            return None;
        }
    }
    ec_private_key_data(algorithm, raw.to_vec(), public).ok()
}

macro_rules! try_ec_key {
    ($key:ty, $source:expr, $algorithm:expr, $parser:ident) => {
        if let Ok(key) = <$key>::$parser($source) {
            let scalar = key.to_bytes().to_vec();
            let public = key.public_key().to_sec1_point(false).as_bytes().to_vec();
            return ec_private_key_data($algorithm, scalar, public).ok();
        }
    };
}

fn parse_ec_private_key_der(der: &[u8]) -> Option<PivPrivateKeyData> {
    try_ec_key!(p256::SecretKey, der, PIV_ECC_P256, from_der);
    try_ec_key!(p384::SecretKey, der, PIV_ECC_P384, from_der);
    try_ec_key!(p521::SecretKey, der, PIV_ECC_P521, from_der);
    try_ec_key!(k256::SecretKey, der, PIV_SECP256K1, from_der);
    if let Ok(key) =
        sm2::SecretKey::from_pkcs8_der(der).or_else(|_| sm2::SecretKey::from_sec1_der(der))
    {
        let scalar = key.to_bytes().to_vec();
        let public = key.public_key().to_sec1_point(false).as_bytes().to_vec();
        return ec_private_key_data(PIV_SM2, scalar, public).ok();
    }
    None
}

fn parse_ec_private_key_pem(pem: &str) -> Option<PivPrivateKeyData> {
    try_ec_key!(p256::SecretKey, pem, PIV_ECC_P256, from_pem);
    try_ec_key!(p384::SecretKey, pem, PIV_ECC_P384, from_pem);
    try_ec_key!(p521::SecretKey, pem, PIV_ECC_P521, from_pem);
    try_ec_key!(k256::SecretKey, pem, PIV_SECP256K1, from_pem);
    if let Ok(key) =
        sm2::SecretKey::from_pkcs8_pem(pem).or_else(|_| sm2::SecretKey::from_sec1_pem(pem))
    {
        let scalar = key.to_bytes().to_vec();
        let public = key.public_key().to_sec1_point(false).as_bytes().to_vec();
        return ec_private_key_data(PIV_SM2, scalar, public).ok();
    }
    None
}

fn rsa_private_key_data(mut key: RsaPrivateKey) -> Result<PivPrivateKeyData, String> {
    key.validate().map_err(|_| "invalid RSA private key")?;
    let size = key.size();
    let algorithm = match size {
        128 => PIV_RSA1024,
        256 => PIV_RSA2048,
        384 => PIV_RSA3072,
        512 => PIV_RSA4096,
        _ => return Err(format!("unsupported RSA key size: {} bits", size * 8)),
    };
    if key.primes().len() != 2 {
        return Err("multi-prime RSA keys are not supported".into());
    }
    if key.e() != &rsa::BoxedUint::from(65537u32) {
        return Err("PIV RSA import requires public exponent 65537".into());
    }
    key.precompute()
        .map_err(|_| "failed to compute RSA CRT parameters")?;
    let qinv = key
        .qinv()
        .map(|value| value.retrieve())
        .ok_or("invalid RSA CRT coefficient")?;
    let components = [
        key.primes()[0].to_be_bytes().into_vec(),
        key.primes()[1].to_be_bytes().into_vec(),
        key.dp().ok_or("missing RSA dP")?.to_be_bytes().into_vec(),
        key.dq().ok_or("missing RSA dQ")?.to_be_bytes().into_vec(),
        qinv.to_be_bytes().into_vec(),
    ];
    let subject_public_key_info = key
        .to_public_key()
        .to_public_key_der()
        .map_err(|_| "failed to encode RSA public key")?
        .as_bytes()
        .to_vec();
    Ok(PivPrivateKeyData {
        algorithm,
        components: components.into_iter().map(SecretBytes::new).collect(),
        subject_public_key_info,
    })
}

fn ec_private_key_data(
    algorithm: u8,
    scalar: Vec<u8>,
    public_key: Vec<u8>,
) -> Result<PivPrivateKeyData, String> {
    let subject_public_key_info = public_key_data(algorithm, public_key)?.subject_public_key_info;
    Ok(PivPrivateKeyData {
        algorithm,
        components: vec![SecretBytes::new(scalar)],
        subject_public_key_info,
    })
}

fn ed25519_private_key_data(key: Ed25519SigningKey) -> Result<PivPrivateKeyData, String> {
    let subject_public_key_info =
        public_key_data(PIV_ED25519, key.verifying_key().to_bytes().to_vec())?
            .subject_public_key_info;
    Ok(PivPrivateKeyData {
        algorithm: PIV_ED25519,
        components: vec![SecretBytes::new(key.to_bytes().to_vec())],
        subject_public_key_info,
    })
}

fn public_key_data(algorithm: u8, raw: Vec<u8>) -> Result<PivPublicKeyData, String> {
    validate_raw_public_key(algorithm, &raw)?;
    let (oid, parameters) = match algorithm {
        PIV_ECC_P256 => (
            OID_EC_PUBLIC_KEY,
            Some(Any::encode_from(&OID_P256).map_err(der_error)?),
        ),
        PIV_ECC_P384 => (
            OID_EC_PUBLIC_KEY,
            Some(Any::encode_from(&OID_P384).map_err(der_error)?),
        ),
        PIV_ECC_P521 => (
            OID_EC_PUBLIC_KEY,
            Some(Any::encode_from(&OID_P521).map_err(der_error)?),
        ),
        PIV_SECP256K1 => (
            OID_EC_PUBLIC_KEY,
            Some(Any::encode_from(&OID_SECP256K1).map_err(der_error)?),
        ),
        PIV_SM2 => (
            OID_EC_PUBLIC_KEY,
            Some(Any::encode_from(&OID_SM2).map_err(der_error)?),
        ),
        PIV_ED25519 => (OID_ED25519, None),
        PIV_ED448 => (OID_ED448, None),
        PIV_X448 => (OID_X448, None),
        PIV_MLDSA87 => (OID_MLDSA87, None),
        PIV_MLKEM1024 => (OID_MLKEM1024, None),
        PIV_X25519 => (OID_X25519, None),
        PIV_MLDSA65 => (OID_MLDSA65, None),
        PIV_MLKEM768 => (OID_MLKEM768, None),
        PIV_MLDSA44 => (OID_MLDSA44, None),
        PIV_MLKEM512 => (OID_MLKEM512, None),
        _ => return Err("unsupported PIV public key algorithm".into()),
    };
    let spki = SubjectPublicKeyInfo {
        algorithm: AlgorithmIdentifier { oid, parameters },
        subject_public_key: BitString::from_bytes(&raw).map_err(der_error)?,
    }
    .to_der()
    .map_err(der_error)?;
    Ok(PivPublicKeyData {
        subject_public_key_info: spki,
        raw_public_key: raw,
    })
}

fn validate_raw_public_key(algorithm: u8, raw: &[u8]) -> Result<(), String> {
    match algorithm {
        PIV_ECC_P256 => p256::PublicKey::from_sec1_bytes(raw)
            .map(|_| ())
            .map_err(|_| "invalid P-256 public key".into()),
        PIV_ECC_P384 => p384::PublicKey::from_sec1_bytes(raw)
            .map(|_| ())
            .map_err(|_| "invalid P-384 public key".into()),
        PIV_ECC_P521 => p521::PublicKey::from_sec1_bytes(raw)
            .map(|_| ())
            .map_err(|_| "invalid P-521 public key".into()),
        PIV_SECP256K1 => k256::PublicKey::from_sec1_bytes(raw)
            .map(|_| ())
            .map_err(|_| "invalid secp256k1 public key".into()),
        PIV_SM2 => sm2::PublicKey::from_sec1_bytes(raw)
            .map(|_| ())
            .map_err(|_| "invalid SM2 public key".into()),
        PIV_ED25519 | PIV_X25519 if raw.len() == 32 => Ok(()),
        PIV_ED448 if raw.len() == 57 => Ok(()),
        PIV_X448 if raw.len() == 56 => Ok(()),
        PIV_MLDSA87 if raw.len() == 2592 => Ok(()),
        PIV_MLKEM1024 if raw.len() == 1568 => Ok(()),
        PIV_MLDSA65 if raw.len() == 1952 => Ok(()),
        PIV_MLKEM768 if raw.len() == 1184 => Ok(()),
        PIV_MLDSA44 if raw.len() == 1312 => Ok(()),
        PIV_MLKEM512 if raw.len() == 800 => Ok(()),
        PIV_ED25519 | PIV_X25519 | PIV_MLDSA65 | PIV_MLKEM768 | PIV_MLDSA44 | PIV_MLKEM512
        | PIV_MLDSA87 | PIV_MLKEM1024 | PIV_ED448 | PIV_X448 => {
            Err("invalid public key length".into())
        }
        _ => Err("unsupported PIV public key algorithm".into()),
    }
}

fn subject_name(
    common_name: String,
    organization: Option<String>,
    organizational_unit: Option<String>,
    country: Option<String>,
) -> Result<Name, String> {
    if common_name.is_empty() {
        return Err("common name is required".into());
    }
    let mut fields = vec![format!("CN={}", escape_dn_value(&common_name))];
    if let Some(value) = organization.filter(|value| !value.is_empty()) {
        fields.push(format!("O={}", escape_dn_value(&value)));
    }
    if let Some(value) = organizational_unit.filter(|value| !value.is_empty()) {
        fields.push(format!("OU={}", escape_dn_value(&value)));
    }
    if let Some(value) = country.filter(|value| !value.is_empty()) {
        if value.len() != 2 || !value.bytes().all(|byte| byte.is_ascii_alphabetic()) {
            return Err("country code must contain exactly two ASCII letters".into());
        }
        fields.push(format!("C={}", value.to_ascii_uppercase()));
    }
    Name::from_str(&fields.join(",")).map_err(|_| "invalid certificate subject".into())
}

fn escape_dn_value(value: &str) -> String {
    let chars: Vec<char> = value.chars().collect();
    let mut output = String::new();
    for (index, ch) in chars.iter().enumerate() {
        let edge_space = *ch == ' ' && (index == 0 || index + 1 == chars.len());
        if edge_space
            || (index == 0 && *ch == '#')
            || matches!(*ch, ',' | '+' | '"' | '\\' | '<' | '>' | ';' | '=')
        {
            output.push('\\');
        }
        output.push(*ch);
    }
    output
}

fn subject_alt_name_extension(subject: &Name, names: Vec<String>) -> Result<Extension, String> {
    let names = names
        .into_iter()
        .map(|name| {
            Ia5String::new(name.as_bytes())
                .map(GeneralName::DnsName)
                .map_err(der_error)
        })
        .collect::<Result<Vec<_>, _>>()?;
    SubjectAltName(names)
        .to_extension(subject, &[])
        .map_err(der_error)
}

fn signature_algorithm(algorithm: u8) -> Result<AlgorithmIdentifier, String> {
    let oid = match algorithm {
        PIV_RSA1024 | PIV_RSA2048 | PIV_RSA3072 | PIV_RSA4096 => {
            ObjectIdentifier::new_unwrap("1.2.840.113549.1.1.11")
        }
        PIV_ECC_P256 | PIV_SECP256K1 => ObjectIdentifier::new_unwrap("1.2.840.10045.4.3.2"),
        PIV_ECC_P384 => ObjectIdentifier::new_unwrap("1.2.840.10045.4.3.3"),
        PIV_ECC_P521 => ObjectIdentifier::new_unwrap("1.2.840.10045.4.3.4"),
        PIV_SM2 => ObjectIdentifier::new_unwrap("1.2.156.10197.1.501"),
        PIV_ED25519 => OID_ED25519,
        PIV_ED448 => OID_ED448,
        PIV_MLDSA87 => OID_MLDSA87,
        PIV_MLDSA65 => OID_MLDSA65,
        PIV_MLDSA44 => OID_MLDSA44,
        _ => return Err("unsupported certificate signature algorithm".into()),
    };
    Ok(AlgorithmIdentifier {
        oid,
        parameters: if is_rsa(algorithm) {
            Some(Any::null())
        } else {
            None
        },
    })
}

fn algorithm_from_spki(spki: &SubjectPublicKeyInfo) -> Result<u8, String> {
    match spki.algorithm.oid {
        OID_RSA_ENCRYPTION => {
            let rsa = rsa::PublicKey::from_public_key_der(&spki.to_der().map_err(der_error)?)
                .map_err(|_| "invalid RSA subject public key info")?;
            match rsa.size() {
                128 => Ok(PIV_RSA1024),
                256 => Ok(PIV_RSA2048),
                384 => Ok(PIV_RSA3072),
                512 => Ok(PIV_RSA4096),
                _ => Err("unsupported RSA public key size".into()),
            }
        }
        OID_ED25519 => Ok(PIV_ED25519),
        OID_ED448 => Ok(PIV_ED448),
        OID_X448 => Ok(PIV_X448),
        OID_MLDSA87 => Ok(PIV_MLDSA87),
        OID_MLKEM1024 => Ok(PIV_MLKEM1024),
        OID_X25519 => Ok(PIV_X25519),
        OID_MLDSA65 => Ok(PIV_MLDSA65),
        OID_MLKEM768 => Ok(PIV_MLKEM768),
        OID_MLDSA44 => Ok(PIV_MLDSA44),
        OID_MLKEM512 => Ok(PIV_MLKEM512),
        OID_EC_PUBLIC_KEY => {
            let curve = spki
                .algorithm
                .parameters
                .as_ref()
                .ok_or("EC curve parameters are missing")?;
            let curve = curve
                .decode_as::<ObjectIdentifier>()
                .map_err(|_| "invalid EC curve parameters")?;
            match curve {
                OID_P256 => Ok(PIV_ECC_P256),
                OID_P384 => Ok(PIV_ECC_P384),
                OID_P521 => Ok(PIV_ECC_P521),
                OID_SECP256K1 => Ok(PIV_SECP256K1),
                OID_SM2 => Ok(PIV_SM2),
                _ => Err("unsupported EC curve".into()),
            }
        }
        _ => Err("unsupported subject public key algorithm".into()),
    }
}

fn normalize_signature(algorithm: u8, signature: &[u8]) -> Result<Vec<u8>, String> {
    let scalar_size = match algorithm {
        PIV_ECC_P256 | PIV_SECP256K1 | PIV_SM2 => Some(32),
        PIV_ECC_P384 => Some(48),
        PIV_ECC_P521 => Some(66),
        _ => None,
    };
    let Some(scalar_size) = scalar_size else {
        return Ok(signature.to_vec());
    };
    if let Ok(parsed) = EcSignature::from_der(signature) {
        if parsed.r.as_bytes().len() > scalar_size || parsed.s.as_bytes().len() > scalar_size {
            return Err("ECDSA signature scalar is too large".into());
        }
        return Ok(signature.to_vec());
    }
    if signature.len() != scalar_size * 2 {
        return Err("invalid ECDSA signature encoding".into());
    }
    EcSignature {
        r: Uint::new(&signature[..scalar_size]).map_err(der_error)?,
        s: Uint::new(&signature[scalar_size..]).map_err(der_error)?,
    }
    .to_der()
    .map_err(der_error)
}

fn rsa_pkcs1_v15_input(algorithm: u8, data: &[u8]) -> Result<Vec<u8>, String> {
    const SHA256_DIGEST_INFO_PREFIX: [u8; 19] = [
        0x30, 0x31, 0x30, 0x0D, 0x06, 0x09, 0x60, 0x86, 0x48, 0x01, 0x65, 0x03, 0x04, 0x02, 0x01,
        0x05, 0x00, 0x04, 0x20,
    ];
    let key_size = match algorithm {
        PIV_RSA1024 => 128,
        PIV_RSA2048 => 256,
        PIV_RSA3072 => 384,
        PIV_RSA4096 => 512,
        _ => return Err("unsupported RSA algorithm".into()),
    };
    let digest = Sha256::digest(data);
    let digest_info_size = SHA256_DIGEST_INFO_PREFIX.len() + digest.len();
    let padding_size = key_size - digest_info_size - 3;
    if padding_size < 8 {
        return Err("RSA key is too small for SHA-256 PKCS#1 v1.5".into());
    }
    let mut output = Vec::with_capacity(key_size);
    output.extend_from_slice(&[0, 1]);
    output.resize(2 + padding_size, 0xFF);
    output.push(0);
    output.extend_from_slice(&SHA256_DIGEST_INFO_PREFIX);
    output.extend_from_slice(&digest);
    Ok(output)
}

#[cfg(test)]
fn encode_tlv_length(length: usize, output: &mut Vec<u8>) -> Result<(), String> {
    match length {
        0..=0x7F => output.push(length as u8),
        0x80..=0xFF => output.extend_from_slice(&[0x81, length as u8]),
        0x100..=0xFFFF => {
            output.push(0x82);
            output.extend_from_slice(&(length as u16).to_be_bytes());
        }
        _ => return Err("TLV value is too large".into()),
    }
    Ok(())
}

fn tlv_value<'a>(data: &'a [u8], tags: &[u32]) -> Result<&'a [u8], String> {
    let mut reader = canokey::tlv::TlvReader::new_ber(data, Default::default());
    while let Some(field) = reader.next().map_err(|error| error.to_string())? {
        if tags.contains(&field.tag.value()) {
            return Ok(field.value);
        }
    }
    Err(format!(
        "missing PIV public key field, expected TLV tag in {tags:X?}"
    ))
}

fn is_rsa(algorithm: u8) -> bool {
    matches!(
        algorithm,
        PIV_RSA1024 | PIV_RSA2048 | PIV_RSA3072 | PIV_RSA4096
    )
}

fn der_error(error: impl std::fmt::Display) -> String {
    error.to_string()
}

#[cfg(test)]
mod tests {
    use super::*;
    use ed25519_dalek::pkcs8::EncodePrivateKey as Ed25519EncodePrivateKey;

    #[test]
    fn accepts_all_supported_rsa_metadata_sizes() {
        for (algorithm, bytes) in [
            (PIV_RSA1024, 128),
            (PIV_RSA2048, 256),
            (PIV_RSA3072, 384),
            (PIV_RSA4096, 512),
        ] {
            // Fixed odd modulus exercises the unsigned, big-endian TLV encoding.
            let modulus = vec![0xff; bytes];
            let mut slot = vec![0x81];
            encode_tlv_length(modulus.len(), &mut slot).unwrap();
            slot.extend_from_slice(&modulus);
            slot.extend_from_slice(&[0x82, 3, 1, 0, 1]);

            let metadata = build_piv_public_key(algorithm, slot).unwrap();
            let response =
                parse_piv_public_key_info(algorithm, metadata.subject_public_key_info.clone())
                    .unwrap();
            assert_eq!(
                metadata.subject_public_key_info,
                response.subject_public_key_info
            );
            let key =
                rsa::PublicKey::from_public_key_der(&metadata.subject_public_key_info).unwrap();
            assert_eq!(key.n().to_be_bytes_trimmed_vartime().into_vec(), modulus);
            assert_eq!(
                key.e().to_be_bytes_trimmed_vartime().into_vec(),
                vec![1, 0, 1]
            );
        }
    }

    #[test]
    fn public_key_tlv_accepts_ber_lengths_and_rejects_malformed_fields() {
        assert_eq!(tlv_value(&[0x86, 0x82, 0, 1, 42], &[0x86]).unwrap(), &[42]);
        assert_eq!(
            tlv_value(&[0x81, 1, 0, 0x86, 1, 42], &[0x86]).unwrap(),
            &[42]
        );
        for bytes in [
            &[0x86][..],         // Missing length.
            &[0x86, 0x80, 0, 0], // Indefinite length.
            &[0x86, 0x82, 0],    // Truncated long length.
            &[0x86, 2, 42],      // Truncated value.
            &[0x7f, 0x81],       // Truncated multi-byte tag.
            &[0x81, 1, 42],      // Wanted tag absent.
        ] {
            assert!(tlv_value(bytes, &[0x86]).is_err());
        }
    }

    #[test]
    fn reports_rsa_validation_reason() {
        let error = build_piv_public_key(PIV_RSA2048, vec![0x81, 3, 0x80, 0, 0, 0x82, 3, 1, 0, 1])
            .err()
            .unwrap();
        assert!(error.contains(&rsa::errors::Error::ModulusTooSmall.to_string()));
        assert!(error.contains("modulus: 3 bytes, exponent: 3 bytes"));

        // Exercise both validation errors with a full-width modulus so that
        // the minimum key size check does not reject the fixture first.
        let mut data = vec![0x81, 0x82, 0x01, 0x00];
        data.extend([0xff; 256]);
        data.extend([0x82, 1, 2]);
        let error = build_piv_public_key(PIV_RSA2048, data.clone())
            .err()
            .unwrap();
        assert!(
            error.contains(&rsa::errors::Error::InvalidExponent.to_string()),
            "{error}"
        );
        // Keep the exponent valid when checking an even modulus.
        let (modulus, exponent) = data[4..].split_at_mut(256);
        modulus[255] = 0xfe;
        exponent[2] = 3;
        let error = build_piv_public_key(PIV_RSA2048, data).err().unwrap();
        assert!(
            error.contains(&rsa::errors::Error::InvalidModulus.to_string()),
            "{error}"
        );
    }

    #[test]
    fn prepares_rsa_signing_input() {
        let input = prepare_piv_signing_input(PIV_RSA2048, b"abc".to_vec(), None).unwrap();
        assert_eq!(input.len(), 256);
        assert_eq!(&input[..2], &[0, 1]);
        assert_eq!(
            &input[input.len() - 32..],
            Sha256::digest(b"abc").as_slice()
        );
    }

    #[test]
    fn imports_rsa_pkcs8_with_fixed_width_components() {
        let key = RsaPrivateKey::new(&mut rand::rng(), 1024).unwrap();
        let der = key.to_pkcs8_der().unwrap();
        let parsed = parse_piv_import_file(der.as_bytes().to_vec()).unwrap();
        let key = parsed.private_key.unwrap();
        assert_eq!(key.algorithm, PIV_RSA1024);
        assert_eq!(key.components.len(), 5);
        assert!(key
            .components
            .iter()
            .all(|part| part.as_bytes().len() == 64));
        assert!(key.material(piv::Algorithm::Rsa1024).is_ok());
        assert!(!key.subject_public_key_info.is_empty());
    }

    #[test]
    fn rejects_rsa_import_with_nonstandard_exponent() {
        let key = RsaPrivateKey::new_with_exp(&mut rand::rng(), 1024, 3u32.into()).unwrap();
        assert!(rsa_private_key_data(key).err().unwrap().contains("65537"));
    }

    #[test]
    fn imports_ec_pkcs8_and_derives_matching_public_key() {
        let key = p256::SecretKey::from_slice(&[3; 32]).unwrap();
        let der = key.to_pkcs8_der().unwrap();
        let parsed = parse_piv_import_file(der.as_bytes().to_vec()).unwrap();
        let parsed = parsed.private_key.unwrap();
        assert_eq!(parsed.algorithm, PIV_ECC_P256);
        assert_eq!(parsed.components.len(), 1);
        let public =
            parse_piv_public_key_info(PIV_ECC_P256, parsed.subject_public_key_info.clone())
                .unwrap();
        assert_eq!(public.raw_public_key.len(), 65);

        let sec1 = key.to_sec1_der().unwrap();
        let parsed = parse_piv_import_file(sec1.to_vec()).unwrap();
        assert_eq!(parsed.private_key.unwrap().algorithm, PIV_ECC_P256);
    }

    #[test]
    fn imports_ed25519_pkcs8_seed() {
        let key = Ed25519SigningKey::from_bytes(&[5; 32]);
        let der = key.to_pkcs8_der().unwrap();
        let parsed = parse_piv_import_file(der.as_bytes().to_vec()).unwrap();
        let parsed = parsed.private_key.unwrap();
        assert_eq!(parsed.algorithm, PIV_ED25519);
        assert_eq!(parsed.components.len(), 1);
        assert_eq!(parsed.components[0].as_bytes(), &[5; 32]);
    }

    #[test]
    fn slot_public_key_roundtrips_through_spki() {
        let key = p256::SecretKey::from_slice(&[4; 32]).unwrap();
        let raw = key.public_key().to_sec1_point(false).as_bytes().to_vec();
        let mut slot = vec![0x86];
        encode_tlv_length(raw.len(), &mut slot).unwrap();
        slot.extend_from_slice(&raw);

        let metadata = build_piv_public_key(PIV_ECC_P256, slot).unwrap();
        let response =
            parse_piv_public_key_info(PIV_ECC_P256, metadata.subject_public_key_info.clone())
                .unwrap();
        assert_eq!(
            metadata.subject_public_key_info,
            response.subject_public_key_info
        );
        assert_eq!(metadata.raw_public_key, raw);
    }

    #[test]
    fn normalizes_raw_and_rejects_malformed_der_signatures() {
        let raw = vec![1; 64];
        let der = normalize_signature(PIV_ECC_P256, &raw).unwrap();
        assert!(EcSignature::from_der(&der).is_ok());
        let mut trailing = der;
        trailing.push(0);
        assert!(normalize_signature(PIV_ECC_P256, &trailing).is_err());
    }

    #[test]
    fn builds_and_parses_csr() {
        let key = p256::SecretKey::from_slice(&[7; 32]).unwrap();
        let public = key.public_key().to_sec1_point(false).as_bytes().to_vec();
        let spki = public_key_data(PIV_ECC_P256, public)
            .unwrap()
            .subject_public_key_info;
        let info = prepare_piv_csr(
            "CanoKey, Test".into(),
            Some("CanoKey".into()),
            None,
            Some("CN".into()),
            spki,
            vec!["example.com".into()],
        )
        .unwrap();
        let pem = finish_piv_csr(info, PIV_ECC_P256, vec![1; 64]).unwrap();
        assert!(pem.starts_with("-----BEGIN CERTIFICATE REQUEST-----"));
    }

    #[test]
    fn rejects_csr_signature_algorithm_mismatches() {
        let key = p256::SecretKey::from_slice(&[7; 32]).unwrap();
        let public = key.public_key().to_sec1_point(false).as_bytes().to_vec();
        let spki = public_key_data(PIV_ECC_P256, public)
            .unwrap()
            .subject_public_key_info;
        let info = prepare_piv_csr("CanoKey".into(), None, None, None, spki, Vec::new()).unwrap();

        assert_eq!(
            finish_piv_csr(info, PIV_ECC_P384, vec![1; 96]).unwrap_err(),
            "CSR signature algorithm does not match public key"
        );
    }

    #[test]
    fn builds_parseable_self_signed_certificate() {
        let key = p256::SecretKey::from_slice(&[9; 32]).unwrap();
        let public = key.public_key().to_sec1_point(false).as_bytes().to_vec();
        let spki = public_key_data(PIV_ECC_P256, public)
            .unwrap()
            .subject_public_key_info;
        let tbs = prepare_self_signed_certificate(SelfSignedCertificateParams {
            common_name: "CanoKey".into(),
            organization: None,
            organizational_unit: None,
            country: Some("CN".into()),
            subject_public_key_info: spki,
            serial_number: vec![1],
            not_before: "2026-01-01T00:00:00Z".into(),
            not_after: "2027-01-01T00:00:00Z".into(),
            subject_alternative_names: vec!["example.com".into()],
            key_usage: 0,
            key_usage_critical: true,
            extended_key_usage: vec![],
            include_basic_constraints: false,
        })
        .unwrap();
        let certificate = finish_self_signed_certificate(tbs, PIV_ECC_P256, vec![2; 64]).unwrap();
        let parsed = parse_x509_cert_from_der(certificate).unwrap();
        assert_eq!(parsed.raw_public_key.len(), 65);
        assert!(!parsed.subject_public_key_info.is_empty());
    }

    fn extension_test_params() -> SelfSignedCertificateParams {
        let key = p256::SecretKey::from_slice(&[9; 32]).unwrap();
        let public = key.public_key().to_sec1_point(false).as_bytes().to_vec();
        SelfSignedCertificateParams {
            common_name: "CanoKey login".into(),
            organization: None,
            organizational_unit: None,
            country: None,
            subject_public_key_info: public_key_data(PIV_ECC_P256, public)
                .unwrap()
                .subject_public_key_info,
            serial_number: vec![1],
            not_before: "2026-01-01T00:00:00Z".into(),
            not_after: "2027-01-01T00:00:00Z".into(),
            subject_alternative_names: vec!["example.com".into()],
            key_usage: 1,
            key_usage_critical: true,
            extended_key_usage: vec!["1.3.6.1.5.5.7.3.2".into()],
            include_basic_constraints: true,
        }
    }

    #[test]
    fn macos_capability_requires_wrapping_usage_and_matching_valid_key() {
        let now = 1788912000;
        for (usage, eku, slot, expected) in [
            (1, true, 0x9A, true),
            (1, true, 0x9D, false),
            (16, false, 0x9D, true),
            (4, false, 0x9D, false),
            (16, true, 0x9D, false),
            (0, false, 0x9D, true),
            (16, false, 0x9A, false),
        ] {
            let mut params = extension_test_params();
            params.key_usage = usage;
            if !eku {
                params.extended_key_usage.clear();
            }
            let spki = params.subject_public_key_info.clone();
            let tbs = prepare_self_signed_certificate(params).unwrap();
            let cert = finish_self_signed_certificate(tbs, PIV_ECC_P256, vec![1; 64]).unwrap();
            assert_eq!(
                piv_certificate_supports_macos(cert.clone(), spki.clone(), slot, now),
                expected
            );
            assert!(!piv_certificate_supports_macos(
                cert.clone(),
                vec![],
                slot,
                now
            ));
            assert!(!piv_certificate_supports_macos(
                cert.clone(),
                spki.clone(),
                slot,
                1900000000
            ));
            let mut trailing = cert;
            trailing.push(0);
            assert!(!piv_certificate_supports_macos(trailing, spki, slot, now));
        }
    }

    #[test]
    fn macos_authentication_certificate_preserves_extensions_and_verifiable_signature() {
        use const_oid::AssociatedOid;
        use p256::ecdsa::{
            signature::{Signer, Verifier},
            Signature, SigningKey,
        };
        let tbs = prepare_self_signed_certificate(extension_test_params()).unwrap();
        let decoded = TbsCertificate::from_der(&tbs).unwrap();
        let extensions = decoded.extensions.unwrap();
        assert_eq!(extensions.len(), 4);
        let find = |oid| extensions.iter().find(|e| e.extn_id == oid).unwrap();
        let basic =
            BasicConstraints::from_der(find(BasicConstraints::OID).extn_value.as_bytes()).unwrap();
        assert!(!basic.ca);
        assert!(basic.path_len_constraint.is_none());
        let usage_extension = find(KeyUsage::OID);
        assert!(usage_extension.critical);
        let usage = KeyUsage::from_der(usage_extension.extn_value.as_bytes()).unwrap();
        assert!(usage.digital_signature());
        assert!(!usage.key_cert_sign());
        assert!(!usage.key_encipherment());
        let eku_extension = find(ExtendedKeyUsage::OID);
        assert!(!eku_extension.critical);
        let eku = ExtendedKeyUsage::from_der(eku_extension.extn_value.as_bytes()).unwrap();
        assert_eq!(
            eku.0,
            vec![ObjectIdentifier::new_unwrap("1.3.6.1.5.5.7.3.2")]
        );
        assert!(SubjectAltName::from_der(find(SubjectAltName::OID).extn_value.as_bytes()).is_ok());
        let signing_key = SigningKey::from_slice(&[9; 32]).unwrap();
        let signature: Signature = signing_key.sign(&tbs);
        let certificate = finish_self_signed_certificate(
            tbs.clone(),
            PIV_ECC_P256,
            signature.to_bytes().to_vec(),
        )
        .unwrap();
        let signed = SignedDerObject::from_der(&certificate).unwrap();
        assert_eq!(signed.body.to_der().unwrap(), tbs);
        let signature = Signature::from_der(signed.signature.as_bytes().unwrap()).unwrap();
        signing_key
            .verifying_key()
            .verify(&tbs, &signature)
            .unwrap();
        assert!(parse_x509_cert_from_der(certificate).is_ok());
    }

    #[test]
    fn macos_key_management_certificates_allow_wrapping_without_authentication_eku() {
        use const_oid::AssociatedOid;
        for is_rsa in [false, true] {
            let mut params = extension_test_params();
            params.common_name = "CanoKey Mac keychain".into();
            params.extended_key_usage.clear();
            params.key_usage = if is_rsa { 4 } else { 16 };
            if is_rsa {
                let key = RsaPrivateKey::new(&mut rand::rng(), 2048).unwrap();
                params.subject_public_key_info = key
                    .to_public_key()
                    .to_public_key_der()
                    .unwrap()
                    .as_bytes()
                    .to_vec();
            }
            let spki = params.subject_public_key_info.clone();
            let tbs = prepare_self_signed_certificate(params).unwrap();
            let decoded = TbsCertificate::from_der(&tbs).unwrap();
            let extensions = decoded.extensions.unwrap();
            let usage = extensions
                .iter()
                .find(|e| e.extn_id == KeyUsage::OID)
                .unwrap();
            assert!(usage.critical);
            let usage = KeyUsage::from_der(usage.extn_value.as_bytes()).unwrap();
            assert_eq!(usage.key_encipherment(), is_rsa);
            assert_eq!(usage.key_agreement(), !is_rsa);
            assert!(!usage.digital_signature());
            assert!(!usage.key_cert_sign());
            assert!(extensions
                .iter()
                .all(|e| e.extn_id != ExtendedKeyUsage::OID));
            let basic = extensions
                .iter()
                .find(|e| e.extn_id == BasicConstraints::OID)
                .unwrap();
            assert!(
                !BasicConstraints::from_der(basic.extn_value.as_bytes())
                    .unwrap()
                    .ca
            );
            let (algorithm, signature_len) = if is_rsa {
                (PIV_RSA2048, 256)
            } else {
                (PIV_ECC_P256, 64)
            };
            let certificate =
                finish_self_signed_certificate(tbs, algorithm, vec![1; signature_len]).unwrap();
            assert!(piv_certificate_supports_macos(
                certificate.clone(),
                spki,
                0x9D,
                1788912000
            ));
            assert!(parse_x509_cert_from_der(certificate).is_ok());
        }
    }

    #[test]
    fn certificate_extensions_can_be_customized_or_omitted() {
        use const_oid::AssociatedOid;
        let mut params = extension_test_params();
        params.key_usage = 3;
        params.key_usage_critical = false;
        params.extended_key_usage.push("1.3.6.1.5.5.7.3.4".into());
        let encoded = prepare_self_signed_certificate(params).unwrap();
        let decoded = TbsCertificate::from_der(&encoded).unwrap();
        let extensions = decoded.extensions.unwrap();
        let usage = extensions
            .iter()
            .find(|e| e.extn_id == KeyUsage::OID)
            .unwrap();
        assert!(!usage.critical);
        assert!(KeyUsage::from_der(usage.extn_value.as_bytes())
            .unwrap()
            .non_repudiation());
        let eku = extensions
            .iter()
            .find(|e| e.extn_id == ExtendedKeyUsage::OID)
            .unwrap();
        assert_eq!(
            ExtendedKeyUsage::from_der(eku.extn_value.as_bytes())
                .unwrap()
                .0
                .len(),
            2
        );

        let mut params = extension_test_params();
        params.key_usage = 0;
        params.extended_key_usage.clear();
        params.include_basic_constraints = false;
        params.subject_alternative_names.clear();
        let encoded = prepare_self_signed_certificate(params).unwrap();
        assert!(TbsCertificate::from_der(&encoded)
            .unwrap()
            .extensions
            .is_none());
    }

    #[test]
    fn rejects_ca_usage_and_invalid_eku_oid() {
        let mut params = extension_test_params();
        params.key_usage = 32;
        assert!(prepare_self_signed_certificate(params)
            .unwrap_err()
            .contains("unsupported end-entity"));
        let mut params = extension_test_params();
        params.extended_key_usage = vec!["clientAuth".into()];
        assert!(prepare_self_signed_certificate(params)
            .unwrap_err()
            .contains("invalid extended key usage"));
    }

    #[test]
    fn encodes_post_quantum_spki_and_certificate_with_standard_oid() {
        let public = public_key_data(PIV_MLDSA65, vec![0; 1952]).unwrap();
        let spki = SubjectPublicKeyInfo::from_der(&public.subject_public_key_info).unwrap();
        assert_eq!(spki.algorithm.oid, OID_MLDSA65);
        let tbs = prepare_self_signed_certificate(SelfSignedCertificateParams {
            common_name: "ML-DSA-65".into(),
            organization: None,
            organizational_unit: None,
            country: None,
            subject_public_key_info: public.subject_public_key_info,
            serial_number: vec![1],
            not_before: "2026-01-01T00:00:00Z".into(),
            not_after: "2027-01-01T00:00:00Z".into(),
            subject_alternative_names: vec![],
            key_usage: 0,
            key_usage_critical: true,
            extended_key_usage: vec![],
            include_basic_constraints: false,
        })
        .unwrap();
        let certificate = finish_self_signed_certificate(tbs, PIV_MLDSA65, vec![0; 3309]).unwrap();
        assert!((5000..=6131).contains(&certificate.len()));
        assert!(parse_x509_cert_from_der(certificate).is_ok());
    }

    #[test]
    fn roundtrips_piv_pqc_slot_metadata_with_the_standard_oids() {
        for (algorithm, tag, oid, length) in [
            (PIV_ED448, 0x86, OID_ED448, 57),
            (PIV_X448, 0x86, OID_X448, 56),
            (PIV_MLDSA87, 0x87, OID_MLDSA87, 2592),
            (PIV_MLKEM1024, 0x88, OID_MLKEM1024, 1568),
            (PIV_MLDSA44, 0x87, OID_MLDSA44, 1312),
            (PIV_MLKEM512, 0x88, OID_MLKEM512, 800),
            (PIV_MLDSA65, 0x87, OID_MLDSA65, 1952),
            (PIV_MLKEM768, 0x88, OID_MLKEM768, 1184),
            (PIV_MLDSA65, 0x86, OID_MLDSA65, 1952),
            (PIV_MLKEM768, 0x86, OID_MLKEM768, 1184),
        ] {
            let raw = vec![0x42; length];
            let mut slot = vec![tag];
            encode_tlv_length(length, &mut slot).unwrap();
            slot.extend_from_slice(&raw);
            let public = build_piv_public_key(algorithm, slot.clone()).unwrap();
            if tag != 0x86 {
                slot[0] = if tag == 0x87 { 0x88 } else { 0x87 };
                assert!(build_piv_public_key(algorithm, slot).is_err());
            }
            let spki = SubjectPublicKeyInfo::from_der(&public.subject_public_key_info).unwrap();
            assert_eq!(spki.algorithm.oid, oid);
            assert!(spki.algorithm.parameters.is_none());
            assert_eq!(
                parse_piv_public_key_info(algorithm, public.subject_public_key_info)
                    .unwrap()
                    .raw_public_key,
                raw
            );
            assert!(public_key_data(algorithm, vec![0; length - 1]).is_err());
        }
        assert_eq!(signature_algorithm(PIV_MLDSA44).unwrap().oid, OID_MLDSA44);
        assert!(signature_algorithm(PIV_MLKEM512).is_err());
    }

    #[test]
    fn parses_multiple_pem_blocks() {
        let key = RsaPrivateKey::new(&mut rand::rng(), 1024).unwrap();
        let pem = key
            .to_pkcs8_pem(rsa::pkcs8::LineEnding::LF)
            .unwrap()
            .to_string();
        let parsed = parse_piv_import_file(pem.into_bytes()).unwrap();
        assert_eq!(parsed.private_key.unwrap().algorithm, PIV_RSA1024);
    }

    #[test]
    fn validates_and_normalizes_country_code() {
        let valid = subject_name("CanoKey".into(), None, None, Some("cn".into())).unwrap();
        assert!(valid.to_string().contains("C=CN"));

        assert!(subject_name("CanoKey".into(), None, None, Some("China".into())).is_err());
        assert!(subject_name("CanoKey".into(), None, None, Some("C1".into())).is_err());
        assert!(subject_name("CanoKey".into(), None, None, Some("中国".into())).is_err());
    }

    #[test]
    fn rejects_invalid_private_key_in_certificate_pem_bundle() {
        let key = p256::SecretKey::from_slice(&[11; 32]).unwrap();
        let public = key.public_key().to_sec1_point(false).as_bytes().to_vec();
        let spki = public_key_data(PIV_ECC_P256, public)
            .unwrap()
            .subject_public_key_info;
        let tbs = prepare_self_signed_certificate(SelfSignedCertificateParams {
            common_name: "CanoKey".into(),
            organization: None,
            organizational_unit: None,
            country: None,
            subject_public_key_info: spki,
            serial_number: vec![1],
            not_before: "2026-01-01T00:00:00Z".into(),
            not_after: "2027-01-01T00:00:00Z".into(),
            subject_alternative_names: vec![],
            key_usage: 0,
            key_usage_critical: true,
            extended_key_usage: vec![],
            include_basic_constraints: false,
        })
        .unwrap();
        let certificate = finish_self_signed_certificate(tbs, PIV_ECC_P256, vec![1; 64]).unwrap();
        let certificate_pem = x509_cert::Certificate::from_der(&certificate)
            .unwrap()
            .to_pem(der::pem::LineEnding::LF)
            .unwrap();
        let bundle = format!(
            "-----BEGIN PRIVATE KEY-----\nAA==\n-----END PRIVATE KEY-----\n{certificate_pem}"
        );

        let error = parse_piv_import_file(bundle.into_bytes()).err().unwrap();
        assert_eq!(error, "PEM contains an unsupported or invalid private key");
    }
}
