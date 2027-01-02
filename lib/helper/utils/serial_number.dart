String serialNumberToDecimal(String hexSerial) =>
    BigInt.tryParse(hexSerial, radix: 16)?.toString() ?? hexSerial;
