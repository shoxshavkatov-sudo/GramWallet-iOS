import Foundation
import CryptoKit

public enum CellError: Error, LocalizedError {
    case bitOverflow
    case refOverflow
    case invalidBOC
    case unsupportedBOCFlags

    public var errorDescription: String? {
        switch self {
        case .bitOverflow: return "Превышен лимит битов в ячейке (1023)."
        case .refOverflow: return "Превышен лимит ссылок в ячейке (4)."
        case .invalidBOC: return "Неверный формат Bag of Cells (BOC)."
        case .unsupportedBOCFlags: return "Неподдерживаемые флаги BOC."
        }
    }
}

public final class Cell: @unchecked Sendable {
    public let bits: [Bool]
    public let refs: [Cell]
    public let isExotic: Bool

    public init(bits: [Bool] = [], refs: [Cell] = [], isExotic: Bool = false) {
        self.bits = bits
        self.refs = refs
        self.isExotic = isExotic
    }

    public var bitCount: Int { bits.count }

    public var maxDepth: Int {
        if refs.isEmpty { return 0 }
        return (refs.map { $0.maxDepth }.max() ?? 0) + 1
    }

    /// Standard TON Cell representation hash (SHA-256).
    public func hash() -> Data {
        var data = Data()
        let d1 = UInt8(refs.count) + (isExotic ? 8 : 0)
        let fullBytes = bits.count / 8
        let remainder = bits.count % 8
        let d2 = UInt8(fullBytes + (remainder > 0 ? fullBytes + 1 : fullBytes))
        data.append(d1)
        data.append(d2)
        data.append(topUppedBytes())

        for ref in refs {
            let depth = UInt16(ref.maxDepth)
            data.append(UInt8(depth >> 8))
            data.append(UInt8(depth & 0xFF))
        }
        for ref in refs {
            data.append(ref.hash())
        }
        return Data(SHA256.hash(data: data))
    }

    public func topUppedBytes() -> Data {
        var padded = bits
        if padded.count % 8 != 0 {
            padded.append(true)
            while padded.count % 8 != 0 {
                padded.append(false)
            }
        }
        var bytes = Data(capacity: padded.count / 8)
        for i in stride(from: 0, to: padded.count, by: 8) {
            var byte: UInt8 = 0
            for j in 0..<8 {
                if padded[i + j] {
                    byte |= (1 << (7 - j))
                }
            }
            bytes.append(byte)
        }
        return bytes
    }

    public func toBOC(hasIdx: Bool = false, hasCRC32: Bool = true) -> Data {
        let cells = topologicalSort()
        var indexById: [ObjectIdentifier: Int] = [:]
        for (idx, cell) in cells.enumerated() {
            indexById[ObjectIdentifier(cell)] = idx
        }

        let cellCount = cells.count
        let refSize = bytesNeeded(for: cellCount)

        var serializedCells: [Data] = []
        serializedCells.reserveCapacity(cellCount)
        var totalCellBytes = 0
        for cell in cells {
            var cellData = Data()
            let d1 = UInt8(cell.refs.count) + (cell.isExotic ? 8 : 0)
            let fullBytes = cell.bits.count / 8
            let remainder = cell.bits.count % 8
            let d2 = UInt8(fullBytes + (remainder > 0 ? fullBytes + 1 : fullBytes))
            cellData.append(d1)
            cellData.append(d2)
            cellData.append(cell.topUppedBytes())
            for ref in cell.refs {
                let refIdx = indexById[ObjectIdentifier(ref)]!
                cellData.append(encodeUInt(refIdx, byteCount: refSize))
            }
            totalCellBytes += cellData.count
            serializedCells.append(cellData)
        }

        let offsetSize = bytesNeeded(for: totalCellBytes)
        var out = Data()
        // Magic: 0xb5ee9c72
        out.append(contentsOf: [0xB5, 0xEE, 0x9C, 0x72])
        // Flags: has_idx (0x80), has_crc32c (0x40), has_cache_bits (0x20), size_bytes (3 bits)
        var flags = UInt8(refSize & 0x07)
        if hasIdx { flags |= 0x80 }
        if hasCRC32 { flags |= 0x40 }
        out.append(flags)
        out.append(UInt8(offsetSize))
        out.append(encodeUInt(cellCount, byteCount: refSize)) // cells count
        out.append(encodeUInt(1, byteCount: refSize))         // roots count = 1
        out.append(encodeUInt(0, byteCount: refSize))         // absent = 0
        out.append(encodeUInt(totalCellBytes, byteCount: offsetSize)) // tot_cells_size
        out.append(encodeUInt(0, byteCount: refSize))         // root 0 index

        if hasIdx {
            var runningOffset = 0
            for cellData in serializedCells {
                runningOffset += cellData.count
                out.append(encodeUInt(runningOffset, byteCount: offsetSize))
            }
        }

        for cellData in serializedCells {
            out.append(cellData)
        }

        if hasCRC32 {
            let crc = Self.crc32c(out)
            out.append(UInt8(crc & 0xFF))
            out.append(UInt8((crc >> 8) & 0xFF))
            out.append(UInt8((crc >> 16) & 0xFF))
            out.append(UInt8((crc >> 24) & 0xFF))
        }
        return out
    }

    public static func fromBOC(_ data: Data) throws -> Cell {
        guard data.count >= 10 else { throw CellError.invalidBOC }
        var offset = 0
        func readBytes(_ n: Int) throws -> Data {
            guard offset + n <= data.count else { throw CellError.invalidBOC }
            let slice = data[offset..<(offset + n)]
            offset += n
            return Data(slice)
        }
        func readUInt(_ n: Int) throws -> Int {
            let bytes = try readBytes(n)
            var val = 0
            for b in bytes {
                val = (val << 8) | Int(b)
            }
            return val
        }

        let magic = try readBytes(4)
        guard magic == Data([0xB5, 0xEE, 0x9C, 0x72]) else {
            throw CellError.invalidBOC
        }
        let flagsByte = try readUInt(1)
        let hasIdx = (flagsByte & 0x80) != 0
        let hasCRC32 = (flagsByte & 0x40) != 0
        let hasCacheBits = (flagsByte & 0x20) != 0
        if hasCacheBits && !hasIdx {
            throw CellError.unsupportedBOCFlags
        }
        let refSize = flagsByte & 0x07
        let offsetSize = try readUInt(1)
        let cellCount = try readUInt(refSize)
        let rootCount = try readUInt(refSize)
        _ = try readUInt(refSize) // absent
        let totalCellBytes = try readUInt(offsetSize)

        var rootIndices: [Int] = []
        for _ in 0..<rootCount {
            rootIndices.append(try readUInt(refSize))
        }
        if hasIdx {
            _ = try readBytes(cellCount * offsetSize)
        }

        let cellsPayload = try readBytes(totalCellBytes)
        if hasCRC32 {
            _ = try readBytes(4)
        }

        struct RawCell {
            let bits: [Bool]
            let refIndices: [Int]
            let isExotic: Bool
        }

        var rawCells: [RawCell] = []
        rawCells.reserveCapacity(cellCount)
        var p = 0
        for _ in 0..<cellCount {
            guard p + 2 <= cellsPayload.count else { throw CellError.invalidBOC }
            let d1 = cellsPayload[cellsPayload.startIndex + p]
            let d2 = cellsPayload[cellsPayload.startIndex + p + 1]
            p += 2

            let refCount = Int(d1 & 0x07)
            let isExotic = (d1 & 0x08) != 0
            let hasHashes = (d1 & 0x10) != 0
            if hasHashes {
                let levelMask = Int(d1 >> 5)
                let hashCount = levelMask.nonzeroBitCount + 1
                p += hashCount * (32 + 2)
            }

            let isAligned = (d2 & 0x01) == 0
            let dataByteCount = Int((d2 >> 1) + (d2 & 0x01))
            guard p + dataByteCount <= cellsPayload.count else { throw CellError.invalidBOC }
            let bitBytes = Data(cellsPayload[(cellsPayload.startIndex + p)..<(cellsPayload.startIndex + p + dataByteCount)])
            p += dataByteCount

            var bits: [Bool] = []
            bits.reserveCapacity(dataByteCount * 8)
            for b in bitBytes {
                for bitIdx in (0..<8).reversed() {
                    bits.append((b & (1 << bitIdx)) != 0)
                }
            }
            if !isAligned {
                while let last = bits.last, !last {
                    bits.removeLast()
                }
                if !bits.isEmpty {
                    bits.removeLast()
                }
            }

            var refs: [Int] = []
            for _ in 0..<refCount {
                guard p + refSize <= cellsPayload.count else { throw CellError.invalidBOC }
                var idx = 0
                for _ in 0..<refSize {
                    idx = (idx << 8) | Int(cellsPayload[cellsPayload.startIndex + p])
                    p += 1
                }
                refs.append(idx)
            }
            rawCells.append(RawCell(bits: bits, refIndices: refs, isExotic: isExotic))
        }

        var builtCells = [Cell?](repeating: nil, count: cellCount)
        for i in (0..<cellCount).reversed() {
            let raw = rawCells[i]
            let childRefs = try raw.refIndices.map { idx -> Cell in
                guard idx < cellCount, let child = builtCells[idx] else {
                    throw CellError.invalidBOC
                }
                return child
            }
            builtCells[i] = Cell(bits: raw.bits, refs: childRefs, isExotic: raw.isExotic)
        }

        guard let firstRoot = rootIndices.first, let root = builtCells[firstRoot] else {
            throw CellError.invalidBOC
        }
        return root
    }

    private func topologicalSort() -> [Cell] {
        var visited = Set<ObjectIdentifier>()
        var order: [Cell] = []
        func dfs(_ cell: Cell) {
            let id = ObjectIdentifier(cell)
            if visited.contains(id) { return }
            visited.insert(id)
            for ref in cell.refs {
                dfs(ref)
            }
            order.append(cell)
        }
        dfs(self)
        return Array(order.reversed())
    }

    private func bytesNeeded(for value: Int) -> Int {
        if value == 0 { return 1 }
        var bytes = 0
        var v = value
        while v > 0 {
            bytes += 1
            v >>= 8
        }
        return bytes
    }

    private func encodeUInt(_ value: Int, byteCount: Int) -> Data {
        var data = Data(repeating: 0, count: byteCount)
        var v = value
        for i in (0..<byteCount).reversed() {
            data[i] = UInt8(v & 0xFF)
            v >>= 8
        }
        return data
    }

    private static func crc32c(_ data: Data) -> UInt32 {
        let poly: UInt32 = 0x82F63B78
        var crc: UInt32 = 0xFFFFFFFF
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                if (crc & 1) != 0 {
                    crc = (crc >> 1) ^ poly
                } else {
                    crc >>= 1
                }
            }
        }
        return ~crc
    }
}

public final class CellBuilder {
    private var bits: [Bool] = []
    private var refs: [Cell] = []

    public init() {}

    @discardableResult
    public func storeBit(_ bit: Bool) throws -> CellBuilder {
        guard bits.count + 1 <= 1023 else { throw CellError.bitOverflow }
        bits.append(bit)
        return self
    }

    @discardableResult
    public func storeUInt(_ value: UInt64, bits count: Int) throws -> CellBuilder {
        guard self.bits.count + count <= 1023 else { throw CellError.bitOverflow }
        for i in (0..<count).reversed() {
            bits.append(((value >> i) & 1) != 0)
        }
        return self
    }

    @discardableResult
    public func storeInt(_ value: Int64, bits count: Int) throws -> CellBuilder {
        try storeUInt(UInt64(bitPattern: value), bits: count)
    }

    @discardableResult
    public func storeBytes(_ data: Data) throws -> CellBuilder {
        guard bits.count + data.count * 8 <= 1023 else { throw CellError.bitOverflow }
        for byte in data {
            for i in (0..<8).reversed() {
                bits.append((byte & (1 << i)) != 0)
            }
        }
        return self
    }

    @discardableResult
    public func storeCoins(_ nanotons: UInt64) throws -> CellBuilder {
        if nanotons == 0 {
            return try storeUInt(0, bits: 4)
        }
        var bytes: [UInt8] = []
        var v = nanotons
        while v > 0 {
            bytes.insert(UInt8(v & 0xFF), at: 0)
            v >>= 8
        }
        try storeUInt(UInt64(bytes.count), bits: 4)
        return try storeBytes(Data(bytes))
    }

    @discardableResult
    public func storeAddress(_ address: TonAddress?) throws -> CellBuilder {
        guard let address else {
            return try storeUInt(0, bits: 2) // addr_none$00
        }
        try storeUInt(2, bits: 2) // addr_std$10
        try storeBit(false)       // anycast$0
        try storeInt(Int64(address.workchain), bits: 8)
        return try storeBytes(address.hash)
    }

    @discardableResult
    public func storeRef(_ cell: Cell) throws -> CellBuilder {
        guard refs.count < 4 else { throw CellError.refOverflow }
        refs.append(cell)
        return self
    }

    public func endCell() -> Cell {
        Cell(bits: bits, refs: refs)
    }
}
