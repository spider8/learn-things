/* As peças que o aluno escreve, com a referência de cada uma. Roda depois de todos os
   outros e antes do harness, que as troca pelas do aluno; o nome de cada uma é também o
   que o arquivo do aluno exporta. var, e não const: o Swift e o harness leem __reference como
   propriedade do objeto global. */

type TestPieces = {
  ByteStream: typeof ByteStream;
  Reassembler: typeof Reassembler;
  wrap: typeof wrap;
  unwrap: typeof unwrap;
  TCPReceiver: typeof TCPReceiver;
  TCPSender: typeof TCPSender;
  NetworkInterface: typeof NetworkInterface;
  Router: typeof Router;
  parseRequestLine: typeof parseRequestLine;
  Headers: typeof Headers;
  RequestParser: typeof RequestParser;
  defaultHeaders: typeof defaultHeaders;
  ResponseWriter: typeof ResponseWriter;
  ChunkedBody: typeof ChunkedBody;
  HTTPConnection: typeof HTTPConnection;
  PersistentConnection: typeof PersistentConnection;
  internetChecksum: typeof internetChecksum;
  checksumHolds: typeof checksumHolds;
  tcpChecksum: typeof tcpChecksum;
  RTTEstimator: typeof RTTEstimator;
  CongestionControl: typeof CongestionControl;
  toHex: typeof toHex;
  toBits: typeof toBits;
  fromHex: typeof fromHex;
  hasFlag: typeof hasFlag;
  setFlag: typeof setFlag;
  clearFlag: typeof clearFlag;
  toggleFlag: typeof toggleFlag;
  highNibble: typeof highNibble;
  lowNibble: typeof lowNibble;
  joinNibbles: typeof joinNibbles;
  readBits: typeof readBits;
  writeU16: typeof writeU16;
  readU16: typeof readU16;
  writeU32: typeof writeU32;
  readU32: typeof readU32;
  readU16LE: typeof readU16LE;
  buildEthernet: typeof buildEthernet;
  parseEthernet: typeof parseEthernet;
  buildARP: typeof buildARP;
  parseARP: typeof parseARP;
  buildIPv4: typeof buildIPv4;
  parseIPv4: typeof parseIPv4;
  buildPing: typeof buildPing;
  answerPing: typeof answerPing;
  readReply: typeof readReply;
  buildUDP: typeof buildUDP;
  parseUDP: typeof parseUDP;
  buildQuery: typeof buildQuery;
  parseAnswer: typeof parseAnswer;
  buildTCP: typeof buildTCP;
  parseTCP: typeof parseTCP;
  DescriptorRing: typeof DescriptorRing;
  startCard: typeof startCard;
  FrameTransmitter: typeof FrameTransmitter;
  FrameReceiver: typeof FrameReceiver;
  ReceivePoller: typeof ReceivePoller;
};

var __reference: TestPieces = {
  ByteStream, Reassembler, wrap, unwrap, TCPReceiver, TCPSender, NetworkInterface, Router,
  parseRequestLine, Headers, RequestParser, defaultHeaders, ResponseWriter, ChunkedBody, HTTPConnection,
  PersistentConnection,
  internetChecksum, checksumHolds, tcpChecksum, RTTEstimator, CongestionControl,
  toHex, toBits, fromHex, hasFlag, setFlag, clearFlag, toggleFlag, highNibble, lowNibble,
  joinNibbles, readBits, writeU16, readU16, writeU32, readU32, readU16LE,
  buildEthernet, parseEthernet, buildARP, parseARP, buildIPv4, parseIPv4, buildPing, answerPing,
  readReply, buildUDP, parseUDP, buildQuery, parseAnswer, buildTCP, parseTCP,
  DescriptorRing, startCard, FrameTransmitter, FrameReceiver, ReceivePoller,
};
