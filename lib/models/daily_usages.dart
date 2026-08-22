// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'daily_usage.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class DailyUsageAdapter extends TypeAdapter<DailyUsage> {
  @override
  final int typeId = 0;

  @override
  DailyUsage read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DailyUsage(
      date: fields[0] as String,
      instagramCount: fields[1] as int,
      youtubeCount: fields[2] as int,
      instagramLimit: fields[3] as int,
      youtubeLimit: fields[4] as int,
      instagramLocked: fields[5] as bool? ?? false,
      youtubeLocked: fields[6] as bool? ?? false,
      lifeUnlockUsed: fields[7] as bool? ?? false,
      livesUsedCount: fields[8] as int? ?? 0,
      // Field 9 (adUnlockTime) is no longer used; read is skipped gracefully
      // via the dynamic fields map — old records with field 9 are ignored.
    );
  }

  @override
  void write(BinaryWriter writer, DailyUsage obj) {
    writer
      ..writeByte(9)
      ..writeByte(0)
      ..write(obj.date)
      ..writeByte(1)
      ..write(obj.instagramCount)
      ..writeByte(2)
      ..write(obj.youtubeCount)
      ..writeByte(3)
      ..write(obj.instagramLimit)
      ..writeByte(4)
      ..write(obj.youtubeLimit)
      ..writeByte(5)
      ..write(obj.instagramLocked)
      ..writeByte(6)
      ..write(obj.youtubeLocked)
      ..writeByte(7)
      ..write(obj.lifeUnlockUsed)
      ..writeByte(8)
      ..write(obj.livesUsedCount);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DailyUsageAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
