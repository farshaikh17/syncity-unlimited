class_name Zones
extends RefCounted
## Zone types and category/density helpers for city tiles.

enum Type {
	NONE = 0,
	RESIDENTIAL_LOW = 1,
	RESIDENTIAL_MEDIUM = 2,
	RESIDENTIAL_HIGH = 3,
	COMMERCIAL_LOW = 4,
	COMMERCIAL_MEDIUM = 5,
	COMMERCIAL_HIGH = 6,
	INDUSTRIAL_LOW = 7,
	INDUSTRIAL_MEDIUM = 8,
	INDUSTRIAL_HIGH = 9,
}

enum Category { NONE = 0, RESIDENTIAL = 1, COMMERCIAL = 2, INDUSTRIAL = 3 }
enum Density { NONE = 0, LOW = 1, MEDIUM = 2, HIGH = 3 }


static func is_valid(zone_type: int) -> bool:
	return zone_type >= Type.NONE and zone_type <= Type.INDUSTRIAL_HIGH


static func category_of(zone_type: int) -> Category:
	if zone_type >= Type.RESIDENTIAL_LOW and zone_type <= Type.RESIDENTIAL_HIGH:
		return Category.RESIDENTIAL
	if zone_type >= Type.COMMERCIAL_LOW and zone_type <= Type.COMMERCIAL_HIGH:
		return Category.COMMERCIAL
	if zone_type >= Type.INDUSTRIAL_LOW and zone_type <= Type.INDUSTRIAL_HIGH:
		return Category.INDUSTRIAL
	return Category.NONE


static func density_of(zone_type: int) -> Density:
	if zone_type <= Type.NONE or zone_type > Type.INDUSTRIAL_HIGH:
		return Density.NONE
	return (((zone_type - 1) % 3) + 1) as Density
