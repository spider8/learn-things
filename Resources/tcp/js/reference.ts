/* As peças que o aluno escreve, com a referência de cada uma. Roda depois de stack.ts, http.ts e
   beyond.ts e antes do harness, que as troca pelas do aluno; o nome de cada uma é também o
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
};

var __reference: TestPieces = {
  ByteStream, Reassembler, wrap, unwrap, TCPReceiver, TCPSender, NetworkInterface, Router,
  parseRequestLine, Headers, RequestParser, defaultHeaders, ResponseWriter, ChunkedBody, HTTPConnection,
  PersistentConnection,
  internetChecksum, checksumHolds, tcpChecksum, RTTEstimator, CongestionControl,
};
