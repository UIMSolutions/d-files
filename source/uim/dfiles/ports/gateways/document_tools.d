module uim.dfiles.ports.gateways.document_tools;

/// Converters, given the real path of a file. They throw ToolException when unavailable.
interface DocumentTools
{
    const(ubyte)[] officeToPdf(string file);
    string sqliteToHtml(string file);
    const(ubyte)[] plantumlToSvg(const(ubyte)[] source);
    string markdownToHtml(string source);
    string pdfText(string file);
}
