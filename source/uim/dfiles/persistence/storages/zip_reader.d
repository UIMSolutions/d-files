module uim.dfiles.persistence.storages.zip_reader;

import std.algorithm : map;
import std.bitmanip : littleEndianToNative;
import std.mmfile : MmFile;
import std.utf : toUTF8, UTFException, validate;
import etc.c.zlib;
import uim.dfiles.domain.exceptions.business_exception;

/// Reads single files from a ZIP archive without loading the rest. Trusts no size in the archive:
/// std.zip expands beyond the stated size, so a small archive could fill the memory.
final class ZipReader
{
    enum maxEntry = 50_000_000;

    private struct Entry { uint offset, packed, size, crc; ushort method, flags; }
    private MmFile file;
    private const(ubyte)[] data;
    private Entry[string] entries;

    this(string path)
    {
        file = new MmFile(path);
        data = cast(const(ubyte)[]) file[];
        readDirectory();
    }

    string[] names() { return entries.keys; }

    ubyte[] read(string name)
    {
        const entry = name in entries;
        if (!entry) throw new NotFoundException;
        if (entry.size > maxEntry || (entry.flags & 1)) throw new UnsupportedException; // too large, encrypted
        const start = entry.offset + 30UL + number!ushort(entry.offset + 26UL) + number!ushort(entry.offset + 28UL);
        const packed = slice(start, entry.packed);
        auto result = new ubyte[entry.size];
        if (entry.method == 0)
        {
            if (packed.length != result.length) throw new UnsupportedException;
            result[] = packed[];
        }
        else if (entry.method == 8) inflate(packed, result);
        else throw new UnsupportedException;
        if (crc32(crc32(0, null, 0), result.ptr, cast(uint) result.length) != entry.crc)
            throw new UnsupportedException;
        return result;
    }

    private void readDirectory()
    {
        // The end record is followed by a comment of at most 65535 bytes
        const first = data.length > 65_557 ? data.length - 65_557 : 0;
        for (ulong at = data.length; at-- > first;)
        {
            if (data.length - at < 22 || number!uint(at) != 0x06054b50) continue;
            const count = number!ushort(at + 10);
            ulong position = number!uint(at + 16);
            foreach (_; 0 .. count)
            {
                if (number!uint(position) != 0x02014b50) throw new UnsupportedException;
                const nameLength = number!ushort(position + 28);
                entries[decode(slice(position + 46, nameLength))] = Entry(number!uint(position + 42), number!uint(position + 20),
                    number!uint(position + 24), number!uint(position + 16), number!ushort(position + 10),
                    number!ushort(position + 8));
                position += 46 + nameLength + number!ushort(position + 30) + number!ushort(position + 32);
            }
            return;
        }
        throw new UnsupportedException;
    }

    /// Old archives have names in various encodings. Read as Latin-1 they may look odd, but they work.
    private static string decode(const(ubyte)[] raw)
    {
        const text = cast(const(char)[]) raw;
        try
        {
            validate(text);
            return text.idup;
        }
        catch (UTFException)
        {
            return raw.map!(b => dchar(b)).toUTF8;
        }
    }

    private static void inflate(const(ubyte)[] packed, ubyte[] result)
    {
        ubyte[1] none;
        z_stream stream;
        if (inflateInit2(&stream, -15) != Z_OK) throw new UnsupportedException;
        scope (exit) inflateEnd(&stream);
        stream.next_in = packed.ptr;
        stream.avail_in = cast(uint) packed.length;
        stream.next_out = result.length ? result.ptr : none.ptr;
        stream.avail_out = cast(uint) result.length;
        if (etc.c.zlib.inflate(&stream, Z_FINISH) != Z_STREAM_END || stream.total_out != result.length)
            throw new UnsupportedException;
    }

    private T number(T)(ulong at)
    {
        ubyte[T.sizeof] bytes = slice(at, T.sizeof)[0 .. T.sizeof];
        return littleEndianToNative!T(bytes);
    }

    private const(ubyte)[] slice(ulong at, ulong length)
    {
        if (at > data.length || length > data.length - at) throw new UnsupportedException;
        return data[cast(size_t) at .. cast(size_t)(at + length)];
    }
}
