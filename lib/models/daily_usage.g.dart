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
      instagramLocked: fields[5] as bool,
      youtubeLocked: fields[6] as bool,
      adUnlockUsed: fields[7] as bool,
      adExtraReels: fields[8] as int,
      adUnlockTime: fields[9] as DateTime?,
    );
  }

  @override
  void write(BinaryWriter writer, DailyUsage obj) {
    writer
      ..writeByte(10)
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
      ..write(obj.adUnlockUsed)
      ..writeByte(8)
      ..write(obj.adExtraReels)
      ..writeByte(9)
      ..write(obj.adUnlockTime);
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
