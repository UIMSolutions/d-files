module tests.languages_test;

import std.algorithm : canFind, sort;
import std.array : array;
import std.file : readText;
import std.json : JSONValue, parseJSON;
import std.regex : matchAll, regex;

/// Official national languages of the 32 NATO members, and Japanese. Every language has every text.
unittest
{
    static immutable required = ["sq", "nl", "fr", "de", "bg", "en", "hr", "cs", "da", "et", "fi", "sv", "el", "hu",
        "is", "it", "lv", "lt", "lb", "cnr", "mk", "no", "pl", "pt", "ro", "sk", "sl", "es", "tr", "ja"];
    static JSONValue table(string name) { return parseJSON(readText("public/i18n/" ~ name ~ ".json")); }
    static string[] keys(JSONValue v) { return v.object.keys.sort.array; }

    const languages = table("languages");
    const english = keys(table("en"));
    assert(languages.object.length == required.length);
    foreach (code; required)
    {
        assert(code in languages, code);
        auto texts = table(code);
        assert(keys(texts) == english, code);
        foreach (key, text; texts.object) assert(text.str.length, code ~ " " ~ key);
    }

    // Everything the page asks for exists, including the message for each error the API can return
    foreach (m; readText("public/index.html").matchAll(regex(`data-(?:text|placeholder|label)="([^"]+)"`)))
        assert(english.canFind(m[1]), m[1]);
    foreach (m; readText("public/app.js").matchAll(regex(`\bt\('([A-Za-z]+)'\)`)))
        assert(english.canFind(m[1]), m[1]);
    foreach (key; ["login", "session", "throttled", "forbidden", "notFound", "exists", "conflict", "invalid",
        "password", "unsupported", "tool", "internal"])
        assert(english.canFind("err." ~ key), key);
}
