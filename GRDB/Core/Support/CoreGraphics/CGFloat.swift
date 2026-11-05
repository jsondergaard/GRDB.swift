#if canImport(CoreGraphics)
import CoreGraphics
#elseif FullFoundation
import Foundation
#endif

#if canImport(CoreGraphics) || FullFoundation

/// CGFloat adopts DatabaseValueConvertible
extension CGFloat: DatabaseValueConvertible {
    /// Returns a REAL database value.
    public var databaseValue: DatabaseValue {
        Double(self).databaseValue
    }
    
    public static func fromDatabaseValue(_ dbValue: DatabaseValue) -> CGFloat? {
        guard let double = Double.fromDatabaseValue(dbValue) else {
            return nil
        }
        return CGFloat(double)
    }
}
#endif
